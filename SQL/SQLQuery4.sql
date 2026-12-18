USE [Organization];
GO

SELECT *
FROM mapping.Company;

SELECT *
FROM validation.MappingIssues;


SELECT companyId, companyName
FROM DPH.dbo.ERP_Companies
ORDER BY companyId;

SELECT client, COUNT_BIG(*) AS UnitCount
FROM DPH.dbo.Generated_ska100_bht_org
GROUP BY client;


USE [Organization];
GO

SELECT * FROM hr.Organization;
SELECT * FROM hr.OrganizationalUnit;
SELECT * FROM hr.Employee;
SELECT * FROM hr.Employment;
SELECT * FROM hr.EmploymentType;
SELECT * FROM hr.Position;
SELECT * FROM hr.JobClassification;
SELECT * FROM hr.Manager;
SELECT * FROM hr.ManagementAssignment;
SELECT * FROM hr.ReportingRelationship;

USE [DPH];
GO

DECLARE @json nvarchar(max);

SET @json = (
    SELECT
        JSON_QUERY((
            SELECT client, COUNT_BIG(*) AS UnitCount
            FROM dbo.Generated_ska100_bht_org
            GROUP BY client
            FOR JSON PATH
        )) AS OrganizationClients,

        JSON_QUERY((
            SELECT employmentStatus, employmentType,
                   COUNT_BIG(*) AS RecordCount
            FROM dbo.ERP_Employments
            WHERE companyId = '101'
            GROUP BY employmentStatus, employmentType
            FOR JSON PATH, INCLUDE_NULL_VALUES
        )) AS EmploymentCodes,

        JSON_QUERY((
            SELECT attributeId, COUNT_BIG(*) AS RecordCount
            FROM dbo.ERP_Employments_Relations
            WHERE companyId = '101'
            GROUP BY attributeId
            FOR JSON PATH
        )) AS EmploymentRelations,

        JSON_QUERY((
            SELECT attributeId, attributeName,
                   COUNT_BIG(*) AS RecordCount
            FROM dbo.ERP_Attributes
            WHERE companyId = '101'
            GROUP BY attributeId, attributeName
            FOR JSON PATH
        )) AS AttributeTypes,

        JSON_QUERY((
            SELECT relationValueStatus,
                   COUNT_BIG(*) AS RecordCount
            FROM dbo.ERP_Attribute_Relations
            WHERE companyId = '101'
              AND attributeName = 'ORGENHET'
              AND relatedAttributeName = 'RESSNR'
            GROUP BY relationValueStatus
            FOR JSON PATH
        )) AS ManagementRelations

    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
);

SELECT @json AS [Json];