using System;
using System.IO;
using System.Linq;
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
                var panel = app.CreateRibbonPanel("NWC");
                var btnData = new PushButtonData(
                    "NWCExport",
                    "Export NWC",
                    typeof(ExportCommand).Assembly.Location,
                    "RevitNWCExporter.ExportCommand");
                panel.AddItem(btnData);
            }
            catch { /* panel may already exist */ }

            // Auto-export mode (for scheduled headless runs)
            var auto = Environment.GetEnvironmentVariable("REVIT_NWC_AUTOEXPORT");
            if (auto == "1" || auto == "true")
            {
                app.Idling += OnIdlingAutoExport;
            }

            return Result.Succeeded;
        }

        public Result OnShutdown(UIControlledApplication app)
        {
            return Result.Succeeded;
        }

        private void OnIdlingAutoExport(object sender, IdlingEventArgs e)
        {
            var uiapp = (UIApplication)sender;
            var doc = uiapp.ActiveUIDocument?.Document;
            if (doc == null) return;

            // Run once, unsubscribe
            uiapp.Idling -= OnIdlingAutoExport;

            // Execute export via the command
            var cmd = new ExportCommand();
            string msg = "";
            ElementSet elems = null;
            cmd.Execute(new ExternalCommandData(null, uiapp.JournalData), ref msg, elems);

            // Exit Revit after export
            var jrn = uiapp.Application.Journal;
            jrn.Command = "Internal";
            jrn.CommandId = "ID_APP_EXIT";
        }
    }
}
