using System;
using System.IO;
using System.Web.Script.Serialization;

namespace RevitNWCExporter
{
    /// <summary>
    /// Export configuration loaded from JSON.
    /// Supports multiple lookup paths for flexibility.
    /// </summary>
    public class Config
    {
        public ModelConfig[] Models { get; set; }
        public ExportConfig Export { get; set; }
        public SafetyConfig Safety { get; set; }

        /// <summary>
        /// Load config from the first available path.
        /// Search order: RVT folder → Addins folder → env var → defaults
        /// </summary>
        public static Config Load(string[] searchPaths)
        {
            foreach (var path in searchPaths)
            {
                if (!string.IsNullOrEmpty(path) && File.Exists(path))
                {
                    try
                    {
                        var js = new JavaScriptSerializer();
                        return js.Deserialize<Config>(File.ReadAllText(path));
                    }
                    catch (Exception ex)
                    {
                        Logger.Warn($"Config load failed for '{path}': {ex.Message}");
                    }
                }
            }
            // Return defaults
            return new Config
            {
                Export = new ExportConfig(),
                Safety = new SafetyConfig()
            };
        }
    }

    public class ModelConfig
    {
        public string Path { get; set; }
        public string Name { get; set; }
        public bool Enabled { get; set; } = true;
        public string[] Views { get; set; }
    }

    public class ExportConfig
    {
        public string OutputDirectory { get; set; }
        public string[] ViewNames { get; set; }
        public string Coordinates { get; set; } = "Shared";
        public bool ConvertElementProperties { get; set; } = true;
        public bool DivideFileIntoLevels { get; set; } = false;
        public bool SeparateFiles { get; set; } = false;
        public string Parameter { get; set; } = "Comments";
        public string ExportScope { get; set; } = "model";
        public bool StopOnError { get; set; } = false;
    }

    public class SafetyConfig
    {
        public int MinFreeDiskGb { get; set; } = 10;
        public int MaxExportTimeMinutes { get; set; } = 60;
        public bool BackupExistingNwc { get; set; } = true;
    }

    /// <summary>
    /// Simple file-based logger for export operations.
    /// </summary>
    public static class Logger
    {
        private static string _logDir;
        private static string _logFile;
        private static string _level = "INFO";

        public static void Init(string logDir, string level = "INFO")
        {
            _logDir = logDir;
            _level = level;
            _logFile = Path.Combine(_logDir, $"nwc_export_{DateTime.Now:yyyyMMdd}.log");
            Directory.CreateDirectory(_logDir);
        }

        public static void Info(string msg) => Write("INFO", msg);
        public static void Warn(string msg) => Write("WARN", msg);
        public static void Error(string msg) => Write("ERROR", msg);

        private static void Write(string level, string msg)
        {
            if (_logFile == null) return;
            try
            {
                var line = $"[{DateTime.Now:yyyy-MM-dd HH:mm:ss}] [{level}] {msg}";
                File.AppendAllText(_logFile, line + Environment.NewLine);
            }
            catch { /* silent — logging should never crash the exporter */ }
        }
    }
}
