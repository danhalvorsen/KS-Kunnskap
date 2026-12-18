USE [Organization];
GO

-- Employee
CREATE OR ALTER VIEW hr.Employee
AS
SELECT
    e.companyId AS OrganizationCode,
    e.personId AS EmployeeNumber,
    e.firstName AS FirstName,
    e.surname AS LastName,
    CAST(NULL AS varchar(15)) AS NationalIdentityNumber,
    CAST(NULL AS nvarchar(256)) AS FiksExternalId
FROM DPH.dbo.ERP_Employees e
WHERE e.companyId = '101';
GO

-- Leader
CREATE OR ALTER VIEW hr.Leader
AS
SELECT
    e.OrganizationCode,
    e.EmployeeNumber,
    e.FirstName,
    e.LastName
FROM hr.Employee e
WHERE EXISTS
(
    SELECT 1
    FROM hr.DepartmentLeadership dl
    WHERE dl.OrganizationCode = e.OrganizationCode
        AND dl.LeaderEmployeeNumber = e.EmployeeNumber
);
GO

-- Results
SELECT
    OrganizationCode,
    EmployeeNumber,
    FirstName,
    LastName
FROM hr.Employee;

SELECT * FROM hr.Leader;
GO