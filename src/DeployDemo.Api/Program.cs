using Microsoft.AspNetCore.Diagnostics.HealthChecks;
using Microsoft.Extensions.Diagnostics.HealthChecks;

var builder = WebApplication.CreateBuilder(args);

// ---- Configuracion por ambiente ----
// Lee variables de entorno y appsettings.{Environment}.json
var environmentName = builder.Environment.EnvironmentName;
var appVersion = builder.Configuration["App:Version"] ?? "1.4.0";
var featureNewPricing = builder.Configuration.GetValue<bool>("Features:NewPricing");

// Ejemplo de "secret" leido SOLO desde variable de entorno (NUNCA desde el codigo)
// En desarrollo se carga desde launchSettings.json; en CI desde GitHub Secrets.
var dbConnection = Environment.GetEnvironmentVariable("DB_CONNECTION");

// ---- Health Checks (Fase 4: post-despliegue) ----
builder.Services.AddHealthChecks()
    .AddCheck("self", () => HealthCheckResult.Healthy("API responde"))
    .AddCheck("dependencies", () =>
    {
        // Simulacion de check de dependencia (BD, cache, etc.)
        var ok = !string.IsNullOrEmpty(dbConnection);
        return ok
            ? HealthCheckResult.Healthy("Dependencias OK")
            : HealthCheckResult.Degraded("Falta configuracion de DB");
    }, tags: new[] { "ready" });

var app = builder.Build();

// ---- Endpoints ----
app.MapGet("/", () => Results.Ok(new
{
    service = "DeployDemo.Api",
    version = appVersion,
    environment = environmentName,
    featureNewPricing,
    timestampUtc = DateTime.UtcNow
}));

app.MapGet("/api/info", () => Results.Ok(new
{
    version = appVersion,
    environment = environmentName,
    features = new { newPricing = featureNewPricing }
}));

// /health responde a liveness (esta vivo el proceso?)
app.MapHealthChecks("/health", new HealthCheckOptions
{
    Predicate = _ => false,
    ResponseWriter = async (ctx, report) =>
    {
        ctx.Response.ContentType = "application/json";
        await ctx.Response.WriteAsync(
            $"{{\"status\":\"{report.Status}\",\"version\":\"{appVersion}\"}}");
    }
});

// /readiness responde si la app esta lista para recibir trafico
app.MapHealthChecks("/readiness", new HealthCheckOptions
{
    Predicate = check => check.Tags.Contains("ready"),
    ResponseWriter = async (ctx, report) =>
    {
        ctx.Response.ContentType = "application/json";
        var entries = string.Join(",", report.Entries.Select(e =>
            $"\"{e.Key}\":\"{e.Value.Status}\""));
        await ctx.Response.WriteAsync(
            $"{{\"status\":\"{report.Status}\",\"checks\":{{{entries}}}}}");
    }
});

app.Run();
