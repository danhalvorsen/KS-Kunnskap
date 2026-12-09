using MaskinPortalen.Tests.TestApi.Departments;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddSingleton<KsRequestCapture>();

var app = builder.Build();
app.MapKsDepartmentEndpoints();
app.Run();

public partial class Program;
