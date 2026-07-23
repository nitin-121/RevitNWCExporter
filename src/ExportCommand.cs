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
    public class ExportCommand : IExternalCommand
    {
        public Result Execute(ExternalCommandData cmdData, ref string msg, ElementSet elems)
        {
            var doc = cmdData.Application.ActiveUIDocument?.Document;
            if (doc == null)
            {
                ShowMsg("No active document open.");
                return Result.Failed;
            }

            var cfg = Config.Load(doc);
            var outputDir = cfg.OutputDirectory;
            if (string.IsNullOrEmpty(outputDir))
                outputDir = Path.Combine(
                    Path.GetDirectoryName(doc.PathName) ?? Environment.GetFolderPath(Environment.SpecialFolder.Desktop),
                    "NWC_Exports");
            Directory.CreateDirectory(outputDir);

            var views = GetExportViews(doc, cfg.ViewNames);
            if (!views.Any())
            {
                ShowMsg("No 3D views found to export.\n\nCheck ViewNames in export_config.json or ensure 3D views exist.");
                return Result.Failed;
            }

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
                        Coordinates = cfg.Coordinates ?? "Shared",
                        ConvertElementProperties = cfg.ConvertElementProperties,
                        DivideFileIntoLevels = cfg.DivideFileIntoLevels,
                        SeparateFiles = cfg.SeparateFiles,
                        Parameter = cfg.Parameter ?? "Comments",
                        StopOnError = false
                    };

                    var fileName = Sanitize(view.Name) + ".nwc";
                    doc.Export(outputDir, fileName, opts);
                    ok++;
                }
                catch (Exception ex)
                {
                    fail++;
                    errors.Add($"[{DateTime.Now:HH:mm:ss}] {view.Name}: {ex.Message}");
                }
            }

            if (errors.Any())
                File.AppendAllLines(Path.Combine(outputDir, "nwc_errors.log"), errors);

            ShowMsg($"NWC Export Complete\n\nExported: {ok}\nFailed:   {fail}\nOutput:   {outputDir}");
            return Result.Succeeded;
        }

        private List<View3D> GetExportViews(Document doc, string[] names)
        {
            var views = new FilteredElementCollector(doc)
                .OfClass(typeof(View3D))
                .Cast<View3D>()
                .Where(v => !v.IsTemplate)
                .ToList();

            if (names != null && names.Length > 0 && names[0] != "")
                views = views.Where(v => names.Contains(v.Name)).ToList();

            return views;
        }

        private static string Sanitize(string name)
        {
            foreach (char c in Path.GetInvalidFileNameChars())
                name = name.Replace(c, '_');
            return name;
        }

        private static void ShowMsg(string msg)
        {
            TaskDialog.Show("NWC Exporter", msg);
        }
    }
}
