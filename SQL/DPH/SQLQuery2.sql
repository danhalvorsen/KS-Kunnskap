SELECT 'Attribute definitions' AS Source, COUNT_BIG(*) AS RecordCount
FROM DPH.dbo.ERP_Attributes
WHERE companyId = '101'
    AND attributeId = 'Z10'

UNION ALL

SELECT 'Employment relations', COUNT_BIG(*)
FROM DPH.dbo.ERP_Employments_Relations
WHERE companyId = '101'
    AND attributeId = 'Z10'

UNION ALL

SELECT 'Attribute relations', COUNT_BIG(*)
FROM DPH.dbo.ERP_Attribute_Relations
WHERE companyId = '101'
    AND attributeId = 'Z10'

UNION ALL

SELECT 'Related attribute relations', COUNT_BIG(*)
FROM DPH.dbo.ERP_Attribute_Relations
WHERE companyId = '101'
    AND relatedAttributeId = 'Z10';