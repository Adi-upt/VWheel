namespace VWheel.Application.Ports.Outbound;

public interface ILocalizationPort
{
    string CurrentLanguage { get; }

    void SetLanguage(string languageCode);

    string Get(string key);
}
