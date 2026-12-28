using VWheel.Domain.Models;

namespace VWheel.Application.Ports.Outbound;

public interface IConfigRepositoryPort
{
    AppConfig Load();

    void Save(AppConfig config);
}
