using System;
using System.IO;
using System.Web.Script.Serialization;

namespace RevitNWCExporter
{
    public class Config
    {
        public string OutputDirectory { get; set; }
        public string[] ViewNames { get; set; }
        public string Coordinates { get; set; } = "Shared";
        public bool ConvertElementProperties { get; set; } = true;
        public bool DivideFileIntoLevels { get; set; } = false;
        public bool SeparateFiles { get; set; } = false;
        public string Parameter { get; set; } = "Comments";
        public string ExportScope { get; set; } = "model";

        public static Config Load(Document doc)
        {
            var paths = new[]
            {
                Path.Combine(Path.GetDirectoryName(doc.PathName) ?? "", "export_config.json"),
                Path.Combine(Path.GetDirectoryName(typeof(Config).Assembly.Location), "..\\config\\export_config.json"),
                Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData),
                    "Autodesk\\Revit\\Addins\\export_config.json")
            };

            foreach (var p in paths)
            {
                if (File.Exists(p))
                {
                    try
                    {
                        var js = new JavaScriptSerializer();
                        return js.Deserialize<Config>(File.ReadAllText(p)) ?? new Config();
                    }
                    catch { /* try next path */ }
                }
            }
            return new Config();
        }
    }
}
