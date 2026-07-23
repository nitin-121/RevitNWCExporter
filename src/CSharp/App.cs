using System;
using System.IO;
using Autodesk.Revit.UI;
using Autodesk.Revit.DB;

namespace RevitNWCExporter
{
    public class App : IExternalApplication
    {
        public Result OnStartup(UIControlledApplication app)
        {
            try
            {
                // Create ribbon panel
                var panel = app.CreateRibbonPanel("NWC Export");
                var btnData = new PushButtonData(
                    "NWCExport",
                    "Export NWC",
                    typeof(ExportCommand).Assembly.Location,
                    "RevitNWCExporter.ExportCommand");
                panel.AddItem(btnData);
            }
            catch (Exception ex)
            {
                // Panel may already exist from another session; log and continue
                string logDir = Path.Combine(
                    Path.GetDirectoryName(typeof(App).Assembly.Location) ?? Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "logs");
                Directory.CreateDirectory(logDir);
                File.AppendAllText(Path.Combine(logDir, "nwc_startup.log"),
                    $"[{DateTime.Now}] UI init: {ex.Message}\n");
            }

            // AUTO-EXPORT MODE — for scheduled / headless runs
            // Triggered by setting environment variable REVIT_NWC_AUTOEXPORT=1
            var autoExport = Environment.GetEnvironmentVariable("REVIT_NWC_AUTOEXPORT");
            if (autoExport == "1" || string.Equals(autoExport, "true", StringComparison.OrdinalIgnoreCase))
            {
                app.Idling += OnAutoExport;
            }

            return Result.Succeeded;
        }

        public Result OnShutdown(UIControlledApplication app)
        {
            return Result.Succeeded;
        }

        private void OnAutoExport(object sender, IdlingEventArgs e)
        {
            var uiapp = (UIApplication)sender;

            // Get the active document
            var doc = uiapp.ActiveUIDocument?.Document;
            if (doc == null) return; // Wait for document to load

            // Run export once, then unsubscribe
            uiapp.Idling -= OnAutoExport;

            try
            {
                // Execute the export command
                var cmd = new ExportCommand();
                string msg = "";
                ElementSet elems = null;
                cmd.Execute(new ExternalCommandData(null, null), ref msg, elems);
            }
            catch (Exception ex)
            {
                string logDir = Path.Combine(
                    Path.GetDirectoryName(typeof(App).Assembly.Location) ?? Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "logs");
                Directory.CreateDirectory(logDir);
                File.AppendAllText(Path.Combine(logDir, "nwc_autoexport.log"),
                    $"[{DateTime.Now}] Auto-export error: {ex}\n");
            }
            finally
            {
                // Exit Revit after export completes
                try
                {
                    var jrn = uiapp.Application.Journal;
                    // Use the Revit internal exit command
                    jrn.Command = "Internal";
                    jrn.CommandId = "ID_APP_EXIT";
                }
                catch
                {
                    // If journal exit fails, leave Revit open for manual close
                }
            }
        }
    }
}
