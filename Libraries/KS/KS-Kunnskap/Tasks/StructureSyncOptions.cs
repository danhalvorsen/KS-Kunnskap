namespace KS_Kunnskap.Tasks;

public sealed class StructureSyncOptions
{
    public const string SectionName = "StructureSync";

    public Guid FiksOrgId { get; set; }

    public string InputFilePath { get; set; } = string.Empty;

    public DepartmentSyncOperation Operation { get; set; }
}

public enum DepartmentSyncOperation
{
    FullSync,
    Add,
    Update,
    Delete
}
