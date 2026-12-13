-- ============================================================================
-- Cleanup_Unused_Tables_Keep_16_Active.sql
-- Mục đích: Xóa 9 bảng không được hệ thống sử dụng (0 API / 0 UI sử dụng),
-- chỉ giữ lại đúng 16 bảng đang vận hành thực tế trong VnuaCare-API:
--   1. vc_users                  9. vc_internal_medicine_exams
--   2. vc_staffs                10. vc_specialist_exams
--   3. vc_doctors               11. vc_diagnostic_reports
--   4. vc_departments           12. vc_lab_indicator_catalog
--   5. vc_specialties           13. vc_lab_test_orders
--   6. vc_checkup_campaigns     14. vc_lab_test_results
--   7. vc_health_checkup_records 15. vc_email_logs
--   8. vc_vital_signs           16. vc_audit_logs
-- Cách chạy:
--   sqlcmd -S . -d VnuaCareDB -U sa -P "123456aA@$" -f 65001 -b -i "Docs\migrations\Cleanup_Unused_Tables_Keep_16_Active.sql"
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- 1. Gỡ khóa ngoại và cột service_id (không dùng) trên vc_lab_test_orders trước khi xóa vc_medical_services
    DECLARE @fkName SYSNAME;
    SELECT TOP 1 @fkName = fk.name
    FROM sys.foreign_keys fk
    INNER JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
    WHERE fk.parent_object_id = OBJECT_ID(N'dbo.vc_lab_test_orders')
      AND COL_NAME(fkc.parent_object_id, fkc.parent_column_id) = N'service_id';

    IF @fkName IS NOT NULL
    BEGIN
        EXEC(N'ALTER TABLE dbo.vc_lab_test_orders DROP CONSTRAINT [' + @fkName + N'];');
    END;

    IF COL_LENGTH(N'dbo.vc_lab_test_orders', N'service_id') IS NOT NULL
    BEGIN
        ALTER TABLE dbo.vc_lab_test_orders DROP COLUMN service_id;
    END;

    -- 2. Xóa 9 bảng không sử dụng theo đúng thứ tự bảng con trước -> bảng cha sau
    IF OBJECT_ID(N'dbo.vc_staff_registered_services', N'U') IS NOT NULL DROP TABLE dbo.vc_staff_registered_services;
    IF OBJECT_ID(N'dbo.vc_campaign_registrations', N'U')    IS NOT NULL DROP TABLE dbo.vc_campaign_registrations;
    IF OBJECT_ID(N'dbo.vc_medical_services', N'U')          IS NOT NULL DROP TABLE dbo.vc_medical_services;

    IF OBJECT_ID(N'dbo.vc_prescription_details', N'U')      IS NOT NULL DROP TABLE dbo.vc_prescription_details;
    IF OBJECT_ID(N'dbo.vc_prescriptions', N'U')             IS NOT NULL DROP TABLE dbo.vc_prescriptions;
    IF OBJECT_ID(N'dbo.vc_medication_catalog', N'U')        IS NOT NULL DROP TABLE dbo.vc_medication_catalog;

    IF OBJECT_ID(N'dbo.vc_health_record_diagnoses', N'U')   IS NOT NULL DROP TABLE dbo.vc_health_record_diagnoses;
    IF OBJECT_ID(N'dbo.vc_disease_catalog', N'U')           IS NOT NULL DROP TABLE dbo.vc_disease_catalog;

    IF OBJECT_ID(N'dbo.vc_imaging_attachments', N'U')       IS NOT NULL DROP TABLE dbo.vc_imaging_attachments;

    COMMIT TRANSACTION;
    PRINT N'Đã xóa 9 bảng không sử dụng thành công! Chỉ giữ lại 16 bảng đang dùng thực tế.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @Err NVARCHAR(4000) = ERROR_MESSAGE();
    RAISERROR(@Err, 16, 1);
END CATCH;
GO
