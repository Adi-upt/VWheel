using System.Text.Json;
using VWheel.Application.Ports.Outbound;
using VWheel.Domain.Models;

namespace VWheel.Infrastructure.Adapters.Persistence;

public sealed class JsonConfigRepositoryAdapter : IConfigRepositoryPort
{
    private static readonly JsonSerializerOptions SerializerOptions = new()
    {
        WriteIndented = true
    };

    private readonly string _configFilePath;

    public JsonConfigRepositoryAdapter(string? configFilePath = null)
    {
        if (!string.IsNullOrWhiteSpace(configFilePath))
        {
            _configFilePath = configFilePath;
            return;
        }

        string appDataDir = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        _configFilePath = Path.Combine(appDataDir, "VWheel", "config.json");
    }

    public AppConfig Load()
    {
        try
        {
            if (!File.Exists(_configFilePath))
            {
                return new AppConfig();
            }

            string json = File.ReadAllText(_configFilePath);
            AppConfig? loaded = JsonSerializer.Deserialize<AppConfig>(json, SerializerOptions);
            return loaded ?? new AppConfig();
        }
        catch
        {
            return new AppConfig();
        }
    }

    public void Save(AppConfig config)
    {
        try
        {
            string? directory = Path.GetDirectoryName(_configFilePath);
            if (!string.IsNullOrWhiteSpace(directory))
            {
                Directory.CreateDirectory(directory);
            }

            string json = JsonSerializer.Serialize(config, SerializerOptions);
            File.WriteAllText(_configFilePath, json);
        }
        catch
        {
        }
    }
}
