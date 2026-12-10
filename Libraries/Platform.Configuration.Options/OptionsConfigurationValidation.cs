using FluentValidation;
using Microsoft.Extensions.Configuration;

namespace Platform.Configuration.Options;

public static class OptionsConfigurationValidation
{
    public static IReadOnlyList<string> Validate<TOptions, TValidator>(
        IConfigurationSection configurationSection,
        Action<TOptions>? configure = null)
        where TOptions : class, new()
        where TValidator : IValidator<TOptions>, new()
    {
        ArgumentNullException.ThrowIfNull(configurationSection);

        var failures = new List<string>();
        TOptions options;

        try
        {
            options = configurationSection.Get<TOptions>() ?? new TOptions();
        }
        catch (InvalidOperationException)
        {
            failures.Add($"{configurationSection.Path}: contains a value with an invalid format.");
            options = new TOptions();
        }

        configure?.Invoke(options);

        foreach (var error in new TValidator().Validate(options).Errors)
        {
            failures.Add(string.IsNullOrWhiteSpace(error.PropertyName)
                ? error.ErrorMessage
                : $"{error.PropertyName}: {error.ErrorMessage}");
        }

        return failures;
    }
}
