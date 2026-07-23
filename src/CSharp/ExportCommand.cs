using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using Autodesk.Revit.Attributes;
using Autodesk.Revit.DB;
using Autodesk.Revit.UI;

namespace RevitNWCExporter
{
    [Transaction(TransactionMode.Manual)]
    [Regeneration(RegenerationOption.Manual)]
    public class ExportCommand : IExternalCommand
    {
        public Result Execute(ExternalCommandData cmdData, ref string msg, ElementSet elems)
        {
            var doc = cmdData.Application.ActiveUIDocument?.Document;
            if (doc == null)
            {
                ShowMsg("NWC Export Error", "No active document open.\nOpen a Revit project first.");
                return Result.Failed;
            }

            try
            {
                var configPaths = new[]
                {
                    Path.Combine(Path.GetDirectoryName(doc.PathName) ?? "", "export_config.json"),
                    Path.Combine(Path.GetDirectoryName(typeof(ExportCommand).Assembly.Location), "export_config.json"),
                    Environment.GetEnvironmentVariable("REVIT_NWC_CONFIG") ?? ""
                };

                var cfg = Config.Load(configPaths) ?? new Config();
                var logDir = Path.Combine(
                    Path.GetDirectoryName(typeof(ExportCommand).Assembly.Location) ?? Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "logs");
                Directory.CreateDirectory(logDir);

                Logger.Init(logDir);
                Logger.Info("NWC Export started");

                // Set output directory
                var outputDir = cfg.Export.OutputDirectory;
                if (string.IsNullOrEmpty(outputDir))
                {
                    outputDir = Path.Combine(
                        Path.GetDirectoryName(doc.PathName) ?? Environment.GetFolderPath(Environment.SpecialFolder.Desktop),
                        "NWC_Exports");
                }
                Directory.CreateDirectory(outputDir);

                // Collect 3D views
                var views = new FilteredElementCollector(doc)
                    .OfClass(typeof(View3D))
                    .Cast<View3D>()
                    .Where(v => !v.IsTemplate)
                    .ToList();

                if (cfg.Export.ViewNames != null && cfg.Export.ViewNames.Length > 0 && cfg.Export.ViewNames[0] != "")
                {
                    views = views.Where(v => cfg.Export.ViewNames.Contains(v.Name)).ToList();
                }

                if (views.Count == 0)
                {
                    Logger.Warn("No 3D views found to export");
                    ShowMsg("NWC Export", "No 3D views found.\nCheck your model has 3D views enabled for export.");
                    return Result.Failed;
                }

                Logger.Info($"Found {views.Count} view(s) to export");

                // Export each view
                int ok = 0, fail = 0;
                var errors = new List<string>();

                foreach (var view in views)
                {
                    try
                    {
                        var opts = new NavisworksExportOptions
                        {
                            ExportScope = NavisworksExportScope.View,
                            ViewId = view.Id,
                            Coordinates = cfg.Export.Coordinates ?? "Shared",
                            ConvertElementProperties = cfg.Export.ConvertElementProperties,
                            DivideFileIntoLevels = cfg.Export.DivideFileIntoLevels,
                            SeparateFiles = cfg.Export.SeparateFiles,
                            Parameter = cfg.Export.Parameter ?? "Comments",
                            StopOnError = false
                        };

                        var safeName = SanitizeFileName(view.Name);
                        var fileName = $"{safeName}.nwc";
                        var fullPath = Path.Combine(outputDir, fileName);

                        Logger.Info($"Exporting: {view.Name} -> {fullPath}");
                        doc.Export(outputDir, fileName, opts);
                        ok++;

                        Logger.Info($"OK: {view.Name}");
                    }
                    catch (Exception ex)
                    {
                        fail++;
                        errors.Add($"[{DateTime.Now:HH:mm:ss}] {view.Name}: {ex.Message}");
                        Logger.Error($"FAIL: {view.Name}: {ex.Message}");
                    }
                }

                // Write error log
                if (errors.Count > 0)
                {
                    File.WriteAllLines(Path.Combine(outputDir, "nwc_errors.log"), errors);
                }

                Logger.Info($"Export complete: {ok} OK, {fail} FAIL");
                ShowMsg("NWC Export Complete",
                    $"Exported: {ok}\nFailed:   {fail}\nOutput:   {outputDir}\n\n{(fail > 0 ? "Check nwc_errors.log for details." : "")}");

                return fail > 0 ? Result.SucceededWithFalse : Result.Succeeded;
            }
            catch (Exception ex)
            {
                Logger.Error($"Fatal error: {ex}");
                ShowMsg("NWC Export Error", $"Fatal: {ex.Message}");
                return Result.Failed;
            }
        }

        private static string SanitizeFileName(string name)
        {
            foreach (char c in Path.GetInvalidFileNameChars())
                name = name.Replace(c, '_');
            return name;
        }

        private static void ShowMsg(string title, string msg)
        {
            TaskDialog.Show(title, msg);
        }
    }
}
