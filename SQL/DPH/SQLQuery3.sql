USE [DPH];
GO

SET NOCOUNT ON;

SELECT
    DB_NAME() AS DatabaseName,

    JSON_QUERY((
        SELECT
            s.name AS [Schema],
            o.name AS [Name],
            o.type_desc AS ObjectType,

            JSON_QUERY((
                SELECT
                    c.column_id AS Ordinal,
                    c.name AS ColumnName,
                    SCHEMA_NAME(t.schema_id) AS TypeSchema,
                    t.name AS DataType,
                    c.max_length AS MaxLength,
                    c.precision AS [Precision],
                    c.scale AS Scale,
                    c.is_nullable AS IsNullable,
                    c.is_identity AS IsIdentity,
                    c.is_computed AS IsComputed,
                    c.collation_name AS Collation,
                    dc.definition AS DefaultValue,
                    cc.definition AS ComputedExpression
                FROM sys.columns c
                INNER JOIN sys.types t
                    ON c.user_type_id = t.user_type_id
                LEFT JOIN sys.default_constraints dc
                    ON c.default_object_id = dc.object_id
                LEFT JOIN sys.computed_columns cc
                    ON c.object_id = cc.object_id
                    AND c.column_id = cc.column_id
                WHERE c.object_id = o.object_id
                ORDER BY c.column_id
                FOR JSON PATH, INCLUDE_NULL_VALUES
            )) AS [Columns],

            JSON_QUERY((
                SELECT
                    kc.name AS ConstraintName,
                    kc.type_desc AS ConstraintType,
                    c.name AS ColumnName,
                    ic.key_ordinal AS Ordinal
                FROM sys.key_constraints kc
                INNER JOIN sys.index_columns ic
                    ON kc.parent_object_id = ic.object_id
                    AND kc.unique_index_id = ic.index_id
                INNER JOIN sys.columns c
                    ON ic.object_id = c.object_id
                    AND ic.column_id = c.column_id
                WHERE kc.parent_object_id = o.object_id
                    AND ic.key_ordinal > 0
                ORDER BY kc.name, ic.key_ordinal
                FOR JSON PATH
            )) AS [Keys],

            JSON_QUERY((
                SELECT
                    fk.name AS ConstraintName,
                    rs.name AS TargetSchema,
                    rt.name AS TargetTable,
                    fk.delete_referential_action_desc AS OnDelete,
                    fk.update_referential_action_desc AS OnUpdate,
                    JSON_QUERY((
                        SELECT
                            pc.name AS SourceColumn,
                            rc.name AS TargetColumn,
                            fkc.constraint_column_id AS Ordinal
                        FROM sys.foreign_key_columns fkc
                        INNER JOIN sys.columns pc
                            ON fkc.parent_object_id = pc.object_id
                            AND fkc.parent_column_id = pc.column_id
                        INNER JOIN sys.columns rc
                            ON fkc.referenced_object_id = rc.object_id
                            AND fkc.referenced_column_id = rc.column_id
                        WHERE fkc.constraint_object_id = fk.object_id
                        ORDER BY fkc.constraint_column_id
                        FOR JSON PATH
                    )) AS ColumnMappings
                FROM sys.foreign_keys fk
                INNER JOIN sys.tables rt
                    ON fk.referenced_object_id = rt.object_id
                INNER JOIN sys.schemas rs
                    ON rt.schema_id = rs.schema_id
                WHERE fk.parent_object_id = o.object_id
                ORDER BY fk.name
                FOR JSON PATH
            )) AS ForeignKeys,

            JSON_QUERY((
                SELECT
                    i.name AS IndexName,
                    i.type_desc AS IndexType,
                    i.is_unique AS IsUnique,
                    i.is_primary_key AS IsPrimaryKey,
                    i.is_disabled AS IsDisabled,
                    i.filter_definition AS FilterDefinition,
                    JSON_QUERY((
                        SELECT
                            c.name AS ColumnName,
                            ic.key_ordinal AS Ordinal,
                            ic.is_descending_key AS IsDescending,
                            ic.is_included_column AS IsIncluded
                        FROM sys.index_columns ic
                        INNER JOIN sys.columns c
                            ON ic.object_id = c.object_id
                            AND ic.column_id = c.column_id
                        WHERE ic.object_id = i.object_id
                            AND ic.index_id = i.index_id
                        ORDER BY ic.index_column_id
                        FOR JSON PATH
                    )) AS [Columns]
                FROM sys.indexes i
                WHERE i.object_id = o.object_id
                    AND i.index_id > 0
                    AND i.is_hypothetical = 0
                ORDER BY i.index_id
                FOR JSON PATH
            )) AS Indexes,

            JSON_QUERY((
                SELECT
                    ck.name AS ConstraintName,
                    ck.definition AS [Definition],
                    ck.is_disabled AS IsDisabled
                FROM sys.check_constraints ck
                WHERE ck.parent_object_id = o.object_id
                FOR JSON PATH
            )) AS CheckConstraints,

            OBJECT_DEFINITION(o.object_id) AS [Definition]

        FROM sys.objects o
        INNER JOIN sys.schemas s
            ON o.schema_id = s.schema_id
        WHERE o.type IN ('U', 'V')
            AND o.is_ms_shipped = 0
        ORDER BY s.name, o.name
        FOR JSON PATH, INCLUDE_NULL_VALUES

    )) AS DatabaseObjects

FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;