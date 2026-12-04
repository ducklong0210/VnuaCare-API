-- ============================================================================
-- VnuaCareDB - File SQL All-In-One chuẩn Cloud (MonsterASP / Azure SQL / SQL Server)
-- 1. Đã bỏ "CREATE SCHEMA dbo;" và bỏ cứng tên "VnuaCareDB." (chạy được với mọi tên DB)
-- 2. Đã bổ sung bảng dbo.vc_email_logs và cột dbo.vc_users.full_name khớp code EF Core hiện tại
-- 3. Đã đổi cột full_name ở vc_doctors/vc_staffs sang NULL để EF Core thêm mới không bị lỗi
-- 4. Đã sắp xếp lại toàn bộ lệnh INSERT theo đúng thứ tự Khóa ngoại (Foreign Key)
-- ============================================================================

-- dbo.vc_checkup_campaigns definition

-- Drop table

-- DROP TABLE dbo.vc_checkup_campaigns;

CREATE TABLE dbo.vc_checkup_campaigns (
	campaign_id int IDENTITY(1,1) NOT NULL,
	campaign_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	campaign_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[year] int NOT NULL,
	start_date date NOT NULL,
	end_date date NOT NULL,
	hospital_partner nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT N'Bệnh viện Đa khoa MEDLATEC' NULL,
	status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'PLANNING' NULL,
	CONSTRAINT PK__vc_check__905B681C7EF8263B PRIMARY KEY (campaign_id),
	CONSTRAINT UQ__vc_check__DE597DBC216DD97E UNIQUE (campaign_code)
);


-- dbo.vc_departments definition

-- Drop table

-- DROP TABLE dbo.vc_departments;

CREATE TABLE dbo.vc_departments (
	department_id int IDENTITY(1,1) NOT NULL,
	department_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	department_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	is_active bit DEFAULT 1 NULL,
	CONSTRAINT PK__vc_depar__C2232422E1F1F295 PRIMARY KEY (department_id),
	CONSTRAINT UQ__vc_depar__EBC3495E7F70CD67 UNIQUE (department_code)
);


-- dbo.vc_disease_catalog definition

-- Drop table

-- DROP TABLE dbo.vc_disease_catalog;

CREATE TABLE dbo.vc_disease_catalog (
	disease_id int IDENTITY(1,1) NOT NULL,
	icd10_code varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	disease_name_vi nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	disease_name_en varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	disease_chapter nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_disea__156270659A7E1DDA PRIMARY KEY (disease_id),
	CONSTRAINT UQ__vc_disea__DEC054C640900C2B UNIQUE (icd10_code)
);


-- dbo.vc_lab_indicator_catalog definition

-- Drop table

-- DROP TABLE dbo.vc_lab_indicator_catalog;

CREATE TABLE dbo.vc_lab_indicator_catalog (
	indicator_id int IDENTITY(1,1) NOT NULL,
	indicator_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	indicator_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	category_group varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	unit nvarchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	ref_min numeric(10,4) NULL,
	ref_max numeric(10,4) NULL,
	ref_text_range nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	gender_specific varchar(10) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'ALL' NULL,
	measuring_device nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_lab_i__C365415020333FF1 PRIMARY KEY (indicator_id),
	CONSTRAINT UQ__vc_lab_i__05BD77396447EAA4 UNIQUE (indicator_code)
);


-- dbo.vc_medical_services definition

-- Drop table

-- DROP TABLE dbo.vc_medical_services;

CREATE TABLE dbo.vc_medical_services (
	service_id int IDENTITY(1,1) NOT NULL,
	service_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	service_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	service_type varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	target_gender varchar(10) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'ALL' NULL,
	is_mandatory bit DEFAULT 1 NULL,
	price numeric(12,2) DEFAULT 0 NULL,
	CONSTRAINT PK__vc_medic__3E0DB8AF5F196EC1 PRIMARY KEY (service_id),
	CONSTRAINT UQ__vc_medic__5C67610B603F7674 UNIQUE (service_code)
);


-- dbo.vc_medication_catalog definition

-- Drop table

-- DROP TABLE dbo.vc_medication_catalog;

CREATE TABLE dbo.vc_medication_catalog (
	medication_id int IDENTITY(1,1) NOT NULL,
	medication_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	brand_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	active_ingredient nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	dosage_form nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	unit nvarchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	CONSTRAINT PK__vc_medic__DD94789B6B4A9F59 PRIMARY KEY (medication_id),
	CONSTRAINT UQ__vc_medic__22CC5A7CDD5291A6 UNIQUE (medication_code)
);


-- dbo.vc_specialties definition

-- Drop table

-- DROP TABLE dbo.vc_specialties;

CREATE TABLE dbo.vc_specialties (
	specialty_id int IDENTITY(1,1) NOT NULL,
	specialty_name nvarchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	specialty_description nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	is_active bit DEFAULT 1 NULL,
	CONSTRAINT PK__vc_speci__A66C2E2A89F3A1D2 PRIMARY KEY (specialty_id)
);


-- dbo.vc_users definition

-- Drop table

-- DROP TABLE dbo.vc_users;

CREATE TABLE dbo.vc_users (
	user_id int IDENTITY(1,1) NOT NULL,
	username varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	full_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	email varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	password_hash varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[role] varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	is_active bit DEFAULT 1 NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	updated_at datetime2 DEFAULT getdate() NULL,
	refresh_token varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	refresh_token_expiry_time datetime2 NULL,
	CONSTRAINT PK__vc_users__B9BE370F7E509824 PRIMARY KEY (user_id),
	CONSTRAINT UQ__vc_users__AB6E6164402671F6 UNIQUE (email),
	CONSTRAINT UQ__vc_users__F3DBC572B819E409 UNIQUE (username)
);


-- dbo.vc_audit_logs definition

-- Drop table

-- DROP TABLE dbo.vc_audit_logs;

CREATE TABLE dbo.vc_audit_logs (
	log_id int IDENTITY(1,1) NOT NULL,
	user_id int NULL,
	action_type varchar(60) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	target_table varchar(60) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	target_record_id int NULL,
	old_data nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	new_data nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	ip_address varchar(45) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_audit__9E2397E0F6766C98 PRIMARY KEY (log_id),
	CONSTRAINT FK__vc_audit___user___690797E6 FOREIGN KEY (user_id) REFERENCES dbo.vc_users(user_id)
);


-- dbo.vc_doctors definition

-- Drop table

-- DROP TABLE dbo.vc_doctors;

CREATE TABLE dbo.vc_doctors (
	doctor_id int IDENTITY(1,1) NOT NULL,
	user_id int NULL,
	doctor_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	full_name nvarchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	license_number varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	hospital_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT N'Bệnh viện Đa khoa MEDLATEC' NULL,
	specialty_id int NULL,
	CONSTRAINT PK__vc_docto__F39935641F76AF34 PRIMARY KEY (doctor_id),
	CONSTRAINT UQ__vc_docto__A676D50089DE1DD8 UNIQUE (doctor_code),
	CONSTRAINT UQ__vc_docto__B9BE370ECF169F99 UNIQUE (user_id),
	CONSTRAINT FK__vc_doctor__user___65370702 FOREIGN KEY (user_id) REFERENCES dbo.vc_users(user_id),
	CONSTRAINT FK_vc_doctors_specialties FOREIGN KEY (specialty_id) REFERENCES dbo.vc_specialties(specialty_id)
);


-- dbo.vc_staffs definition

-- Drop table

-- DROP TABLE dbo.vc_staffs;

CREATE TABLE dbo.vc_staffs (
	staff_id int IDENTITY(1,1) NOT NULL,
	user_id int NULL,
	department_id int NOT NULL,
	employee_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	full_name nvarchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	gender varchar(10) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	date_of_birth date NOT NULL,
	academic_title nvarchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	job_title nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	phone_number varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	address nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	staff_code varchar(55) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	avatar_url varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_staff__1963DD9C1913C428 PRIMARY KEY (staff_id),
	CONSTRAINT UQ__vc_staff__B0AA7345D5970767 UNIQUE (employee_code),
	CONSTRAINT UQ__vc_staff__B9BE370E73F09573 UNIQUE (user_id),
	CONSTRAINT FK__vc_staffs__depar__607251E5 FOREIGN KEY (department_id) REFERENCES dbo.vc_departments(department_id),
	CONSTRAINT FK__vc_staffs__user___5F7E2DAC FOREIGN KEY (user_id) REFERENCES dbo.vc_users(user_id)
);


-- dbo.vc_campaign_registrations definition

-- Drop table

-- DROP TABLE dbo.vc_campaign_registrations;

CREATE TABLE dbo.vc_campaign_registrations (
	registration_id int IDENTITY(1,1) NOT NULL,
	campaign_id int NOT NULL,
	staff_id int NOT NULL,
	scheduled_date date NOT NULL,
	checkin_status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'REGISTERED' NULL,
	checkin_time datetime2 NULL,
	CONSTRAINT PK__vc_campa__22A298F6FBF31805 PRIMARY KEY (registration_id),
	CONSTRAINT FK__vc_campai__campa__7755B73D FOREIGN KEY (campaign_id) REFERENCES dbo.vc_checkup_campaigns(campaign_id),
	CONSTRAINT FK__vc_campai__staff__7849DB76 FOREIGN KEY (staff_id) REFERENCES dbo.vc_staffs(staff_id)
);


-- dbo.vc_health_checkup_records definition

-- Drop table

-- DROP TABLE dbo.vc_health_checkup_records;

CREATE TABLE dbo.vc_health_checkup_records (
	record_id int IDENTITY(1,1) NOT NULL,
	campaign_id int NOT NULL,
	staff_id int NOT NULL,
	sid_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	examination_date date NOT NULL,
	actual_checkup_date date NULL,
	medical_history_personal nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	medical_history_family nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	health_classification nvarchar(10) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	general_conclusion nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	recommendations nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	concluded_by_doctor_id int NULL,
	concluded_at datetime2 NULL,
	status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'DRAFT' NULL,
	report_pdf_url varchar(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_healt__BFCFB4DD2820783E PRIMARY KEY (record_id),
	CONSTRAINT UQ__vc_healt__26CBEF1A35EC3A81 UNIQUE (sid_code),
	CONSTRAINT FK__vc_health__campa__01D345B0 FOREIGN KEY (campaign_id) REFERENCES dbo.vc_checkup_campaigns(campaign_id),
	CONSTRAINT FK__vc_health__concl__03BB8E22 FOREIGN KEY (concluded_by_doctor_id) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_health__staff__02C769E9 FOREIGN KEY (staff_id) REFERENCES dbo.vc_staffs(staff_id)
);


-- dbo.vc_health_record_diagnoses definition

-- Drop table

-- DROP TABLE dbo.vc_health_record_diagnoses;

CREATE TABLE dbo.vc_health_record_diagnoses (
	record_diagnosis_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	disease_id int NOT NULL,
	is_primary bit DEFAULT 0 NULL,
	diagnosis_note nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_healt__101C4AB893FDD9E7 PRIMARY KEY (record_diagnosis_id),
	CONSTRAINT FK__vc_health__disea__336AA144 FOREIGN KEY (disease_id) REFERENCES dbo.vc_disease_catalog(disease_id),
	CONSTRAINT FK__vc_health__recor__32767D0B FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- dbo.vc_internal_medicine_exams definition

-- Drop table

-- DROP TABLE dbo.vc_internal_medicine_exams;

CREATE TABLE dbo.vc_internal_medicine_exams (
	internal_exam_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	circulatory_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	respiratory_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	digestive_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	urinary_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	musculoskeletal_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	neurological_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	conclusion nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	health_class nvarchar(10) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	examining_doctor_id int NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_inter__034345455EF9386B PRIMARY KEY (internal_exam_id),
	CONSTRAINT UQ__vc_inter__BFCFB4DCFADABE5A UNIQUE (record_id),
	CONSTRAINT FK__vc_intern__exami__0F2D40CE FOREIGN KEY (examining_doctor_id) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_intern__recor__0E391C95 FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- dbo.vc_lab_test_orders definition

-- Drop table

-- DROP TABLE dbo.vc_lab_test_orders;

CREATE TABLE dbo.vc_lab_test_orders (
	order_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	service_id int NULL,
	sample_barcode varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	sample_type varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	collected_at datetime2 NULL,
	received_at datetime2 NULL,
	status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'PENDING' NULL,
	CONSTRAINT PK__vc_lab_t__46596229C3BD9F68 PRIMARY KEY (order_id),
	CONSTRAINT FK__vc_lab_te__recor__17C286CF FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE,
	CONSTRAINT FK__vc_lab_te__servi__18B6AB08 FOREIGN KEY (service_id) REFERENCES dbo.vc_medical_services(service_id)
);


-- dbo.vc_lab_test_results definition

-- Drop table

-- DROP TABLE dbo.vc_lab_test_results;

CREATE TABLE dbo.vc_lab_test_results (
	result_id int IDENTITY(1,1) NOT NULL,
	order_id int NOT NULL,
	indicator_id int NOT NULL,
	result_value nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	numeric_value numeric(12,4) NULL,
	flag varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'NORMAL' NULL,
	note nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_lab_t__AFB3C3160A77C4DE PRIMARY KEY (result_id),
	CONSTRAINT FK__vc_lab_te__indic__214BF109 FOREIGN KEY (indicator_id) REFERENCES dbo.vc_lab_indicator_catalog(indicator_id),
	CONSTRAINT FK__vc_lab_te__order__2057CCD0 FOREIGN KEY (order_id) REFERENCES dbo.vc_lab_test_orders(order_id) ON DELETE CASCADE
);


-- dbo.vc_prescriptions definition

-- Drop table

-- DROP TABLE dbo.vc_prescriptions;

CREATE TABLE dbo.vc_prescriptions (
	prescription_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	prescribing_doctor_id int NOT NULL,
	doctor_advice nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	follow_up_date date NULL,
	CONSTRAINT PK__vc_presc__3EE444F85E6D7C4F PRIMARY KEY (prescription_id),
	CONSTRAINT FK__vc_prescr__presc__3B0BC30C FOREIGN KEY (prescribing_doctor_id) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_prescr__recor__3A179ED3 FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- dbo.vc_specialist_exams definition

-- Drop table

-- DROP TABLE dbo.vc_specialist_exams;

CREATE TABLE dbo.vc_specialist_exams (
	specialist_exam_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	specialty_type varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	vision_left_no_glass varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	vision_right_no_glass varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	vision_left_glass varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	vision_right_glass varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	upper_jaw nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	lower_jaw nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	teeth_formula nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	ear_left_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	ear_right_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	nose_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	throat_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	skin_desc nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	surgical_desc nvarchar(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	obstetric_desc nvarchar(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	conclusion nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	health_class nvarchar(10) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	examining_doctor_id int NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_speci__A4E4BF92E6487622 PRIMARY KEY (specialist_exam_id),
	CONSTRAINT FK__vc_specia__exami__13F1F5EB FOREIGN KEY (examining_doctor_id) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_specia__recor__12FDD1B2 FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- dbo.vc_staff_registered_services definition

-- Drop table

-- DROP TABLE dbo.vc_staff_registered_services;

CREATE TABLE dbo.vc_staff_registered_services (
	reg_service_id int IDENTITY(1,1) NOT NULL,
	registration_id int NOT NULL,
	service_id int NOT NULL,
	status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'PENDING' NULL,
	CONSTRAINT PK__vc_staff__1E5DEF42FDEFF1D6 PRIMARY KEY (reg_service_id),
	CONSTRAINT FK__vc_staff___regis__7C1A6C5A FOREIGN KEY (registration_id) REFERENCES dbo.vc_campaign_registrations(registration_id) ON DELETE CASCADE,
	CONSTRAINT FK__vc_staff___servi__7D0E9093 FOREIGN KEY (service_id) REFERENCES dbo.vc_medical_services(service_id)
);


-- dbo.vc_vital_signs definition

-- Drop table

-- DROP TABLE dbo.vc_vital_signs;

CREATE TABLE dbo.vc_vital_signs (
	vital_sign_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	height_cm numeric(5,2) NULL,
	weight_kg numeric(5,2) NULL,
	bmi numeric(4,2) NULL,
	waist_cm numeric(5,2) NULL,
	systolic_bp int NULL,
	diastolic_bp int NULL,
	heart_rate_bpm int NULL,
	respiratory_rate int NULL,
	spo2_percent numeric(4,1) NULL,
	measured_by int NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_vital__022B0744B15BE2ED PRIMARY KEY (vital_sign_id),
	CONSTRAINT UQ__vc_vital__BFCFB4DCE21384D6 UNIQUE (record_id),
	CONSTRAINT FK__vc_vital___measu__09746778 FOREIGN KEY (measured_by) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_vital___recor__0880433F FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- dbo.vc_diagnostic_reports definition

-- Drop table

-- DROP TABLE dbo.vc_diagnostic_reports;

CREATE TABLE dbo.vc_diagnostic_reports (
	report_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	modality_type varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	exam_title nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	technique_description nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	findings_data nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	conclusion nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	image_urls nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	reading_doctor_id int NULL,
	approving_doctor_id int NULL,
	performed_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_diagn__779B7C584F6003ED PRIMARY KEY (report_id),
	CONSTRAINT FK__vc_diagno__appro__27F8EE98 FOREIGN KEY (approving_doctor_id) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_diagno__readi__2704CA5F FOREIGN KEY (reading_doctor_id) REFERENCES dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_diagno__recor__2610A626 FOREIGN KEY (record_id) REFERENCES dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- dbo.vc_imaging_attachments definition

-- Drop table

-- DROP TABLE dbo.vc_imaging_attachments;

CREATE TABLE dbo.vc_imaging_attachments (
	attachment_id int IDENTITY(1,1) NOT NULL,
	report_id int NOT NULL,
	file_url varchar(500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	file_type varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	file_size_bytes bigint NULL,
	caption nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_imagi__B74DF4E23F6F6A7C PRIMARY KEY (attachment_id),
	CONSTRAINT FK__vc_imagin__repor__2BC97F7C FOREIGN KEY (report_id) REFERENCES dbo.vc_diagnostic_reports(report_id) ON DELETE CASCADE
);


-- dbo.vc_prescription_details definition

-- Drop table

-- DROP TABLE dbo.vc_prescription_details;

CREATE TABLE dbo.vc_prescription_details (
	detail_id int IDENTITY(1,1) NOT NULL,
	prescription_id int NOT NULL,
	medication_id int NOT NULL,
	quantity int NOT NULL,
	dosage_instruction nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	duration_days int NULL,
	CONSTRAINT PK__vc_presc__38E9A224C11CB749 PRIMARY KEY (detail_id),
	CONSTRAINT FK__vc_prescr__medic__3EDC53F0 FOREIGN KEY (medication_id) REFERENCES dbo.vc_medication_catalog(medication_id),
	CONSTRAINT FK__vc_prescr__presc__3DE82FB7 FOREIGN KEY (prescription_id) REFERENCES dbo.vc_prescriptions(prescription_id) ON DELETE CASCADE
);
-- dbo.vc_email_logs definition (bổ sung theo Entity VcEmailLogs.cs)
CREATE TABLE dbo.vc_email_logs (
	email_log_id int IDENTITY(1,1) NOT NULL,
	code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	to_email varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	subject nvarchar(500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	body nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	sent_status varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	error_message nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	created_date datetime2 DEFAULT getdate() NOT NULL,
	reference_type varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	reference_id int DEFAULT 0 NOT NULL,
	CONSTRAINT PK_vc_email_logs PRIMARY KEY (email_log_id)
);

-- ============================================================================
-- DỮ LIỆU MẪU (ĐÃ SẮP XẾP ĐÚNG THỨ TỰ KHÓA NGOẠI)
-- ============================================================================

-- Seed data: dbo.vc_checkup_campaigns
INSERT INTO dbo.vc_checkup_campaigns (campaign_code,campaign_name,[year],start_date,end_date,hospital_partner,status) VALUES
	 (N'KSK-VNUA-2023',N'Khám sức khỏe định kỳ Cán bộ, Viên chức VNUA năm 2023',2023,'2023-11-20','2023-12-05',N'Bệnh viện Đa khoa MEDLATEC',N'COMPLETED'),
	 (N'KSK-VNUA-2026',N'Khám sức khỏe định kỳ Cán bộ, Viên chức VNUA năm 2026',2026,'2026-10-15','2026-11-01',N'Bệnh viện Đa khoa MEDLATEC',N'PLANNING');

-- Seed data: dbo.vc_departments
INSERT INTO dbo.vc_departments (department_code,department_name,is_active) VALUES
	 (N'FITA',N'Khoa Công nghệ thông tin',1),
	 (N'FAS',N'Khoa Nông học',1),
	 (N'FVM',N'Khoa Thú y',1),
	 (N'FES',N'Khoa Kinh tế và Phát triển nông thôn',1),
	 (N'FST',N'Khoa Công nghệ thực phẩm',1),
	 (N'FBA',N'Khoa Kế toán và Quản trị kinh doanh',1),
	 (N'FEE',N'Khoa Cơ - Điện',1),
	 (N'FESR',N'Khoa Tài nguyên và Môi trường',1),
	 (N'FASR',N'Khoa Chăn nuôi',1),
	 (N'FFS',N'Khoa Thủy sản',1);
INSERT INTO dbo.vc_departments (department_code,department_name,is_active) VALUES
	 (N'FBES',N'Khoa Công nghệ sinh học',1),
	 (N'FLS',N'Khoa Khoa học xã hội',1),
	 (N'TYTE',N'Trạm Y tế Học viện Nông nghiệp Việt Nam',1),
	 (N'TCCB',N'Ban Tổ chức cán bộ',1),
	 (N'TCKT',N'Ban Tài chính và Kế toán',1),
	 (N'QLDT',N'Ban Quản lý đào tạo',1),
	 (N'CSVC',N'Ban Cơ sở vật chất và Đầu tư',1),
	 (N'VP',N'Văn phòng Học viện',1);

-- Seed data: dbo.vc_disease_catalog
INSERT INTO dbo.vc_disease_catalog (icd10_code,disease_name_vi,disease_name_en,disease_chapter) VALUES
	 (N'E04.1',N'Nhân tuyến giáp đơn độc',N'Nontoxic single thyroid nodule',N'Bệnh nội tiết, dinh dưỡng và chuyển hóa'),
	 (N'E06.3',N'Viêm tuyến giáp tự miễn (Hashimoto)',N'Autoimmune thyroiditis',N'Bệnh nội tiết, dinh dưỡng và chuyển hóa'),
	 (N'Z98.89',N'Trạng thái sau phẫu thuật khác (Đã cắt thùy tuyến giáp)',N'Other specified postprocedural states',N'Yếu tố ảnh hưởng đến tình trạng sức khỏe'),
	 (N'I10',N'Bệnh tăng huyết áp vô căn (nguyên phát)',N'Essential (primary) hypertension',N'Bệnh hệ tuần hoàn'),
	 (N'E78.0',N'Tăng cholesterol máu thuần túy',N'Pure hypercholesterolaemia',N'Bệnh nội tiết, dinh dưỡng và chuyển hóa'),
	 (N'E78.1',N'Tăng triglycerid máu thuần túy',N'Pure hyperglyceridaemia',N'Bệnh nội tiết, dinh dưỡng và chuyển hóa'),
	 (N'E11',N'Bệnh đái tháo đường không phụ thuộc insulin (Type 2)',N'Type 2 diabetes mellitus',N'Bệnh nội tiết, dinh dưỡng và chuyển hóa'),
	 (N'M10.9',N'Bệnh Gút, không xác định (Tăng acid uric)',N'Gout, unspecified',N'Bệnh hệ cơ-xương-khớp và mô liên kết'),
	 (N'J02.9',N'Viêm họng cấp / Hạt xơ thanh sau họng',N'Acute pharyngitis, unspecified',N'Bệnh hệ hô hấp'),
	 (N'K76.0',N'Thoái hóa mỡ của gan (Gan nhiễm mỡ)',N'Fatty (change of) liver, not elsewhere class',N'Bệnh hệ tiêu hóa');

-- Seed data: dbo.vc_lab_indicator_catalog
INSERT INTO dbo.vc_lab_indicator_catalog (indicator_code,indicator_name,category_group,unit,ref_min,ref_max,ref_text_range,gender_specific,measuring_device) VALUES
	 (N'RBC',N'Số lượng hồng cầu (RBC)',N'HEMATOLOGY',N'T/L',4.3200,5.7200,N'4.32-5.72',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'HGB',N'Lượng huyết sắc tố (Hb)',N'HEMATOLOGY',N'g/dL',13.5000,17.5000,N'13.5-17.5',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'HCT',N'Thể tích khối hồng cầu (HCT)',N'HEMATOLOGY',N'%',42.0000,47.0000,N'42.0-47.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'MCV',N'Thể tích trung bình HC (MCV)',N'HEMATOLOGY',N'fL',85.0000,95.0000,N'85-95',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'MCH',N'Lượng Hb trung bình HC (MCH)',N'HEMATOLOGY',N'pg',28.0000,32.0000,N'28.0-32.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'MCHC',N'Nồng độ Hb trung bình HC (MCHC)',N'HEMATOLOGY',N'g/dL',32.0000,36.0000,N'32.0-36.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'RDW_CV',N'Độ phân bố HC (RDW-CV)',N'HEMATOLOGY',N'%',10.0000,16.5000,N'10.0-16.5',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'PLT',N'Số lượng tiểu cầu (PLT)',N'HEMATOLOGY',N'G/L',150.0000,450.0000,N'150-450',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'MPV',N'Thể tích trung bình TC (MPV)',N'HEMATOLOGY',N'fL',4.0000,11.0000,N'4.0-11.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'PCT',N'Thể tích khối tiểu cầu (PCT)',N'HEMATOLOGY',N'%',0.1000,1.0000,N'0.100-1.000',N'ALL',N'Hệ thống Sysmex XN-1000');
INSERT INTO dbo.vc_lab_indicator_catalog (indicator_code,indicator_name,category_group,unit,ref_min,ref_max,ref_text_range,gender_specific,measuring_device) VALUES
	 (N'PDW',N'Độ phân bố TC (PDW)',N'HEMATOLOGY',N'%',10.0000,18.0000,N'10.0-18.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'WBC',N'Số lượng bạch cầu (WBC)',N'HEMATOLOGY',N'G/L',3.5000,10.5000,N'3.5-10.5',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'GRAN_PCT',N'Tỷ lệ % bạch cầu đoạn (GRAN %)',N'HEMATOLOGY',N'%',43.0000,83.0000,N'43.0-83.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'LYM_PCT',N'Tỷ lệ % bạch cầu Lympho',N'HEMATOLOGY',N'%',17.0000,48.0000,N'17.0-48.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'MONO_PCT',N'Tỷ lệ % bạch cầu Mono',N'HEMATOLOGY',N'%',0.0000,10.0000,N'0.0-10.0',N'ALL',N'Hệ thống Sysmex XN-1000'),
	 (N'AST',N'AST (Alinity c)',N'BIOCHEMISTRY',N'U/L',NULL,34.0000,N'(< 34.00)',N'ALL',N'Abbott Alinity c'),
	 (N'ALT',N'ALT (Alinity c)',N'BIOCHEMISTRY',N'U/L',NULL,55.0000,N'(< 55.00)',N'ALL',N'Abbott Alinity c'),
	 (N'GGT',N'Gamma GT (Alinity c)',N'BIOCHEMISTRY',N'U/L',0.0000,64.0000,N'(0 - 64.00)',N'ALL',N'Abbott Alinity c'),
	 (N'GLU',N'Glucose máu (Cobas c502)',N'BIOCHEMISTRY',N'mmol/L',3.9000,5.6000,N'(3.90 - 5.60)',N'ALL',N'Cobas c502'),
	 (N'UREA',N'Ure máu (Alinity c)',N'BIOCHEMISTRY',N'mmol/L',3.2000,7.4000,N'(3.20 - 7.40)',N'ALL',N'Abbott Alinity c');
INSERT INTO dbo.vc_lab_indicator_catalog (indicator_code,indicator_name,category_group,unit,ref_min,ref_max,ref_text_range,gender_specific,measuring_device) VALUES
	 (N'CREAT',N'Creatinin máu (Alinity c)',N'BIOCHEMISTRY',N'µmol/L',53.0000,106.1000,N'(53.00 - 106.10)',N'ALL',N'Abbott Alinity c'),
	 (N'URIC',N'Uric acid máu (Alinity c)',N'BIOCHEMISTRY',N'µmol/L',220.0000,450.0000,N'(220.0 - 450.0)',N'ALL',N'Abbott Alinity c'),
	 (N'TRIGLY',N'Triglyceride (Alinity c)',N'BIOCHEMISTRY',N'mmol/L',0.0000,1.7000,N'(0 - 1.70)',N'ALL',N'Abbott Alinity c'),
	 (N'CHOL',N'Cholesterol toàn phần (Alinity c)',N'BIOCHEMISTRY',N'mmol/L',2.6000,5.2000,N'(2.60 - 5.20)',N'ALL',N'Abbott Alinity c'),
	 (N'HDL_C',N'HDL-Cholesterol (Alinity c)',N'BIOCHEMISTRY',N'mmol/L',1.0300,NULL,N'(> 1.03)',N'ALL',N'Abbott Alinity c'),
	 (N'LDL_C',N'LDL-Cholesterol',N'BIOCHEMISTRY',N'mmol/L',NULL,3.4000,N'(< 3.40)',N'ALL',N'Abbott Alinity c'),
	 (N'URI_SG',N'Tỷ trọng nước tiểu (Mission U500)',N'URINALYSIS',N'',1.0100,1.0250,N'(1.010 - 1.025)',N'ALL',N'Mission U500'),
	 (N'URI_PH',N'pH nước tiểu (Mission U500)',N'URINALYSIS',N'',5.5000,7.0000,N'(5.5 - 7.0)',N'ALL',N'Mission U500'),
	 (N'URI_LEU',N'Bạch cầu nước tiểu (Mission U500)',N'URINALYSIS',N'BC/µL',NULL,NULL,N'Âm tính',N'ALL',N'Mission U500'),
	 (N'URI_NIT',N'Nitrite nước tiểu (Mission U500)',N'URINALYSIS',N'',NULL,NULL,N'Âm tính',N'ALL',N'Mission U500');
INSERT INTO dbo.vc_lab_indicator_catalog (indicator_code,indicator_name,category_group,unit,ref_min,ref_max,ref_text_range,gender_specific,measuring_device) VALUES
	 (N'URI_PRO',N'Protein nước tiểu (Mission U500)',N'URINALYSIS',N'mg/dL',NULL,NULL,N'Âm tính',N'ALL',N'Mission U500'),
	 (N'URI_GLU',N'Glucose nước tiểu (Mission U500)',N'URINALYSIS',N'mg/dL',NULL,NULL,N'Âm tính',N'ALL',N'Mission U500'),
	 (N'URI_RBC',N'Hồng cầu nước tiểu (Mission U500)',N'URINALYSIS',N'HC/µL',NULL,NULL,N'Âm tính',N'ALL',N'Mission U500'),
	 (N'URI_ASC',N'Axit Ascorbic (Mission U500)',N'URINALYSIS',N'mg/dL',NULL,NULL,N'Âm tính',N'ALL',N'Mission U500');

-- Seed data: dbo.vc_medical_services
INSERT INTO dbo.vc_medical_services (service_code,service_name,service_type,target_gender,is_mandatory,price) VALUES
	 (N'CK_NOI',N'Khám CK Nội (Thể lực, tuần hoàn, hô hấp, tiêu hóa...)',N'CLINICAL',N'ALL',1,0.00),
	 (N'SAN_PHU_KHOA',N'Khám sản phụ khoa - Dụng cụ 1 lần',N'CLINICAL',N'FEMALE',1,0.00),
	 (N'US_ABDOMEN',N'Siêu âm bụng tổng quát',N'IMAGING',N'ALL',1,0.00),
	 (N'US_THYROID',N'Siêu âm tuyến giáp',N'IMAGING',N'ALL',1,0.00),
	 (N'US_BREAST',N'Siêu âm tuyến vú',N'IMAGING',N'FEMALE',1,0.00),
	 (N'XRAY_CHEST',N'Chụp X-quang tim phổi thẳng KTS',N'IMAGING',N'ALL',1,0.00),
	 (N'ECG',N'Điện tim 12 chuyển đạo',N'EXPLORATION',N'ALL',1,0.00),
	 (N'ENT_SCOPY',N'Nội soi Tai Mũi Họng',N'EXPLORATION',N'ALL',1,0.00),
	 (N'BLOOD_18',N'Tổng phân tích máu 18 chỉ số',N'LABORATORY',N'ALL',1,0.00),
	 (N'URINE_10',N'Tổng phân tích nước tiểu',N'LABORATORY',N'ALL',1,0.00);
INSERT INTO dbo.vc_medical_services (service_code,service_name,service_type,target_gender,is_mandatory,price) VALUES
	 (N'GLUCOSE',N'Đường máu (Glucose)',N'LABORATORY',N'ALL',1,0.00),
	 (N'URIC_ACID',N'Acid Uric máu',N'LABORATORY',N'ALL',1,0.00),
	 (N'LIPID_PANEL',N'Bộ mỡ máu (Triglycerid, Cholesterol, HDL, LDL)',N'LABORATORY',N'ALL',1,0.00),
	 (N'RENAL_PANEL',N'Bộ chức năng thận (Ure, Creatinin)',N'LABORATORY',N'ALL',1,0.00),
	 (N'LIVER_ENZYME',N'Men gan (AST, ALT, GGT)',N'LABORATORY',N'ALL',1,0.00),
	 (N'HBA1C',N'Xét nghiệm HbA1c (Đường máu 3 tháng)',N'LABORATORY',N'ALL',0,165000.00),
	 (N'HBSAG',N'HBsAg Cobas: Phát hiện virus viêm gan B',N'LABORATORY',N'ALL',0,105000.00),
	 (N'HBSAB',N'HBsAb định lượng: Kháng thể viêm gan B',N'LABORATORY',N'ALL',0,140000.00),
	 (N'AFP_LIVER',N'Tầm soát nguy cơ ung thư Gan (AFP)',N'LABORATORY',N'ALL',0,225000.00),
	 (N'CEA_COLON',N'Tầm soát nguy cơ ung thư Đại tràng (CEA)',N'LABORATORY',N'ALL',0,265000.00);
INSERT INTO dbo.vc_medical_services (service_code,service_name,service_type,target_gender,is_mandatory,price) VALUES
	 (N'PSA_PROSTATE',N'Tầm soát ung thư Tiền liệt tuyến (PSA Total)',N'LABORATORY',N'MALE',0,370000.00);

-- Seed data: dbo.vc_medication_catalog
INSERT INTO dbo.vc_medication_catalog (medication_code,brand_name,active_ingredient,dosage_form,unit) VALUES
	 (N'MED-THY-01',N'Berlthyrox 50mcg',N'Levothyroxine sodium',N'Viên nén',N'Viên'),
	 (N'MED-THY-02',N'Berlthyrox 100mcg',N'Levothyroxine sodium',N'Viên nén',N'Viên'),
	 (N'MED-HYP-01',N'Amlor 5mg',N'Amlodipine',N'Viên nang',N'Viên'),
	 (N'MED-LIP-01',N'Lipitor 20mg',N'Atorvastatin',N'Viên nén bao phim',N'Viên'),
	 (N'MED-LIP-02',N'Fenofibrate 200mg',N'Fenofibrate',N'Viên nang',N'Viên'),
	 (N'MED-URI-01',N'Allopurinol 300mg',N'Allopurinol',N'Viên nén',N'Viên'),
	 (N'MED-ENT-01',N'Siro Bổ phế Nam Hà',N'Bạch chỉ, Cát cánh, Tỳ bà diệp',N'Chai siro 125ml',N'Chai'),
	 (N'MED-VIT-01',N'Vitamin 3B (B1, B6, B12)',N'Thiamine, Pyridoxine, Cyanocobalamin',N'Viên bao đường',N'Viên');

-- Seed data: dbo.vc_specialties
INSERT INTO dbo.vc_specialties (specialty_name,specialty_description,is_active) VALUES
	 (N'Nội khoa tổng quát',N'Khám và điều trị các bệnh nội khoa thông thường',1),
	 (N'Chẩn đoán hình ảnh (X-quang)',N'Chẩn đoán hình ảnh X-quang kỹ thuật số',1),
	 (N'Thăm dò chức năng (Siêu âm)',N'Siêu âm tổng quát, tuyến giáp, tim mạch',1),
	 (N'Tai Mũi Họng',N'Khám và nội soi Tai - Mũi - Họng',1),
	 (N'Thăm dò chức năng (Điện tim)',N'Ghi và đọc điện tâm đồ vi tính 12 cần',1),
	 (N'Nội tổng hợp & Kết luận KSK',N'Đánh giá kết quả khám lâm sàng, cận lâm sàng và phân loại KSK',1),
	 (N'Sản phụ khoa',N'Khám phụ khoa và tầm soát bệnh phụ khoa',1),
	 (N'Mắt',N'Khám thị lực và các bệnh lý về mắt',1),
	 (N'Răng Hàm Mặt',N'Khám răng hàm mặt tổng quát',1),
	 (N'Chuyên khoa Da liễu',N'Khám các bệnh ngoài da, niêm mạc, dị ứng, nấm da',1);
INSERT INTO dbo.vc_specialties (specialty_name,specialty_description,is_active) VALUES
	 (N'Ngoại khoa tổng quát',N'Khám vận động, cột sống, xương khớp, trĩ, thoát vị',1);

-- Seed data: dbo.vc_users
INSERT INTO dbo.vc_users (username,email,password_hash,[role],is_active,created_at,updated_at,refresh_token,refresh_token_expiry_time) VALUES
	 (N'admin',N'admin@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'SUPER_ADMIN',1,'2026-09-10 08:43:10.6500000','2026-10-25 18:07:35.7819368',N'OATvW5EsLH4SbMr44dLOy+spJglUTDmSbKQeC1hiOEc=','2026-11-24 12:48:22.9545843'),
	 (N'longnd',N'longnd@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'SUPER_ADMIN',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'hatv',N'hatv@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-11-16 19:32:51.6271695',N'zdWK1znkQCKU6875s74Ny8tJW45UAvEhDJjcWtsr4aQ=','2026-09-17 15:47:55.4830240'),
	 (N'dungpq',N'dungpq@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'thangnc',N'dun@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-12 10:38:17.6093320',NULL,NULL),
	 (N'kuongnt',N'kuongnt@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'hath',N'hath@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'hieutt',N'hieutt@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'nhamdt',N'nhamdt@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'cuongpv',N'cuongpv@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL);
INSERT INTO dbo.vc_users (username,email,password_hash,[role],is_active,created_at,updated_at,refresh_token,refresh_token_expiry_time) VALUES
	 (N'bachnd',N'bachnd@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'daobta',N'daobta@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'quangtv',N'quangtv@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'huongbtt',N'huongbtt@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'thanhnh',N'thanhnh@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'thanhnh2',N'thanhnh2@vnua.edu.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'STAFF',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'lient',N'nguyenthilu_updated@gmail.com',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'DOCTOR',1,'2026-09-10 08:43:10.6500000','2026-09-13 00:36:15.6239494',NULL,NULL),
	 (N'quynhtt',N'quynhtt@medlatec.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'DOCTOR',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'phanlh',N'phanlh@medlatec.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'DOCTOR',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'tuyetnth',N'tuyetnth@medlatec.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'DOCTOR',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL);
INSERT INTO dbo.vc_users (username,email,password_hash,[role],is_active,created_at,updated_at,refresh_token,refresh_token_expiry_time) VALUES
	 (N'khoidt',N'khoidt@medlatec.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'DOCTOR',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'vinhnv',N'vinhnv@medlatec.vn',N'$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO',N'DOCTOR',1,'2026-09-10 08:43:10.6500000','2026-09-10 08:43:10.6500000',NULL,NULL),
	 (N'longnd2',N'user@example.com',N'$2a$11$qSDwu54yBP7xUsBzhnWFnOwGP9ECsULezNueclgczhh9PvF4JC1du',N'STAFF',1,'2026-09-11 18:25:43.5180830','2026-09-11 11:25:43.3513160',NULL,NULL),
	 (N'bacsi_a',N'nguyenvana@gmail.com',N'$2a$11$4TyayW2aVoV9k4YXWunzfuGjk75JQIsxnZlyukqVqGrar93yCWnaG',N'DOCTOR',1,'2026-09-13 00:10:07.9991592','2026-09-13 00:10:07.9992196',NULL,NULL),
	 (N'bacsi_b',N'nguyenvanb@gmail.com',N'$2a$11$zvLtiCWJ6rEX8mhwkeNAquzaPRKnUJJqknvBnN1oyTd0etxtsHcpK',N'DOCTOR',0,'2026-09-13 00:34:35.6165420','2026-09-13 00:36:47.2146066',NULL,NULL),
	 (N'sdf',N'admi@gmail.comm',N'$2a$11$c0C9ApWc6mIVlYJ7YOtmlO9yIrM9DTFJ9VqWPgRnEtbQxA9S2Ibr2',N'STAFF',0,'2026-11-15 23:46:44.0519167','2026-11-15 23:49:51.5276070',NULL,NULL),
	 (N'ssd',N'admi@gmail.com',N'$2a$11$tTQByMoxFccYyVYaHQXaqeWfJLbRkJYEpSdXniIuZlxmoC74r2mSO',N'STAFF',1,'2026-11-15 23:51:42.2938291','2026-11-16 12:28:33.0610580',N'TTGX+njb2zZ8J82OGVbVvPVDssO4dP9blixq8LDOJQg=','2026-11-23 10:29:56.1280835'),
	 (N'ssss',N'admsi@gmail.com',N'$2a$11$17FUG02ueHtjIbVinRg1aO/FZyvX2fHR3.nUeojy/VZzYwAxIdDES',N'STAFF',1,'2026-11-16 12:08:24.6246624','2026-11-16 19:28:00.6563559',NULL,NULL);

-- Seed data: dbo.vc_doctors
INSERT INTO dbo.vc_doctors (user_id,doctor_code,full_name,license_number,hospital_name,specialty_id) VALUES
	 (17,N'BS-MED-001',N'Bác sĩ Nguyễn Thị Lự (Đã sửa)',N'CCHN-12345/HN',N'Bệnh viện Đa khoa Nông Nghiệp',1),
	 (18,N'BS-MED-002',N'Trần Thế Quỳnh',N'CCHN-003491',N'Bệnh viện Đa khoa MEDLATEC',2),
	 (19,N'BS-MED-003',N'Lê Huy Phan',N'CCHN-005612',N'Bệnh viện Đa khoa MEDLATEC',3),
	 (20,N'BS-MED-004',N'Nguyễn Thị Hồng Tuyết',N'CCHN-007823',N'Bệnh viện Đa khoa MEDLATEC',4),
	 (21,N'BS-MED-005',N'Dương Tuấn Khôi',N'CCHN-008914',N'Bệnh viện Đa khoa MEDLATEC',5),
	 (22,N'BS-MED-006',N'Ngô Văn Vinh',N'CCHN-002155',N'Bệnh viện Đa khoa MEDLATEC',6),
	 (24,N'BS001',N'Bác sĩ Nguyễn Văn A',N'CCHN-12345/HN',N'Bệnh viện Thú y VNUA',1),
	 (25,N'BS002',N'Bác sĩ Nguyễn Văn B',N'CCHN-54321/HN',N'Bệnh viện Thú y VNUA',1);

-- Seed data: dbo.vc_staffs
INSERT INTO dbo.vc_staffs (user_id,department_id,employee_code,full_name,gender,date_of_birth,academic_title,job_title,phone_number,address,staff_code,avatar_url) VALUES
	 (3,1,N'004.006.01411',N'Trần Vũ Hà',N'NAM','1983-06-15',N'Thạc sĩ',N'Ban Mạng và Hệ thống thông tin',N'0912345678',N'Khoa CNTT, Học viện Nông nghiệp Việt Nam',N'STT-272',N'/src/assets/img_avatars/bacsi-1.svg'),
	 (4,1,N'004.006.00101',N'Phạm Quang Dũng',N'NAM','2026-09-12',NULL,NULL,N'09831122323',NULL,N'STT-001',N''),
	 (5,1,N'004.006.00205',N'Phạm Quang Dũng',N'NAM','2026-09-12',NULL,NULL,N'0983111222',NULL,N'STT-002',N''),
	 (6,1,N'004.006.00312',N'Nguyễn Trọng Kương',N'NAM','1980-08-05',N'Tiến sĩ',N'Phó Trưởng khoa, Trưởng BM KHMT',N'0915998877',N'Khoa CNTT, Học viện Nông nghiệp Việt Nam',N'STT-003',NULL),
	 (7,1,N'004.006.00418',N'Hoàng Thị Hà',N'NU','1985-02-14',N'Thạc sĩ',N'Phó Trưởng BM CNPM',N'0988223344',N'Khoa CNTT, Học viện Nông nghiệp Việt Nam',N'STT-004',NULL),
	 (8,1,N'004.006.00520',N'Trần Trung Hiếu',N'NAM','1986-09-28',N'Thạc sĩ',N'Giảng viên BM CNPM',N'0904334455',N'Khoa CNTT, Học viện Nông nghiệp Việt Nam',N'STT-005',NULL),
	 (9,1,N'004.006.00630',N'Đỗ Thị Nhâm',N'NU','1988-12-01',N'Thạc sĩ',N'Giảng viên BM CNPM',N'0913445566',N'Khoa CNTT, Học viện Nông nghiệp Việt Nam',N'STT-006',NULL),
	 (10,18,N'001.001.00005',N'Phạm Văn Cường',N'NAM','1973-05-19',N'Giáo sư',N'Phó Giám đốc Học viện',N'0912111222',N'Nhà Hành chính, Học viện Nông nghiệp VN',N'STT-010',NULL),
	 (11,11,N'004.011.00010',N'Nguyễn Đức Bách',N'NAM','1975-10-10',N'Tiến sĩ',N'Trưởng Khoa CNSH',N'0982333444',N'Khoa CNSH, Học viện Nông nghiệp Việt Nam',N'STT-020',NULL),
	 (12,3,N'004.003.00015',N'Bùi Trần Anh Đào',N'NAM','1978-04-25',N'Tiến sĩ',N'Trưởng Khoa Thú y',N'0973444555',N'Khoa Thú y, Học viện Nông nghiệp VN',N'STT-030',NULL);
INSERT INTO dbo.vc_staffs (user_id,department_id,employee_code,full_name,gender,date_of_birth,academic_title,job_title,phone_number,address,staff_code,avatar_url) VALUES
	 (13,2,N'004.002.00022',N'Trần Văn Quang',N'NAM','1972-07-08',N'PGS. TS.',N'Phó Trưởng Khoa Nông học',N'0903555666',N'Khoa Nông học, Học viện Nông nghiệp VN',N'STT-040',NULL),
	 (14,16,N'002.002.00035',N'Bùi Thị Thu Hương',N'NU','1982-01-17',N'Thạc sĩ',N'Chuyên viên Ban QLĐT',N'0914666777',N'Ban QLĐT, Học viện Nông nghiệp VN',N'STT-050',NULL),
	 (15,1,N'004.006.00742',N'Nguyễn Hải Thanh',N'NAM','1970-11-30',N'PGS. TS.',N'Giảng viên cao cấp BM Mạng',N'0985777888',N'Khoa CNTT, Học viện Nông nghiệp Việt Nam',N'STT-060',NULL),
	 (16,8,N'004.008.00055',N'Nguyễn Hữu Thành',N'NAM','1979-06-22',N'Tiến sĩ',N'Giảng viên Khoa TN&MT',N'0976888999',N'Khoa TN&MT, Học viện Nông nghiệp VN',N'STT-070',NULL),
	 (27,1,N'123',N'ok',N'strinng','2026-09-11',N'sss',N's',N'ss',N'ss',NULL,N''),
	 (28,17,N'wwww',N'xxxx0',N'NAM','2026-11-16',N'xx',N'xxx',N'0123123123',N'xxx',NULL,N'/assets/img_avatars/bacsi-2.svg');

-- Seed data: dbo.vc_campaign_registrations
INSERT INTO dbo.vc_campaign_registrations (campaign_id,staff_id,scheduled_date,checkin_status,checkin_time) VALUES
	 (1,1,'2023-11-22',N'CHECKED_IN','2023-11-22 07:15:00.0000000');

-- Seed data: dbo.vc_health_checkup_records
INSERT INTO dbo.vc_health_checkup_records (campaign_id,staff_id,sid_code,examination_date,actual_checkup_date,medical_history_personal,medical_history_family,health_classification,general_conclusion,recommendations,concluded_by_doctor_id,concluded_at,status,report_pdf_url) VALUES
	 (1,1,N'221123-120002940950','2023-11-22','2023-11-22',N'Tiền sử cắt thùy phải tuyến giáp',N'Chưa ghi nhận bệnh lý di truyền gia đình',N'Loại II',N'Tiền sử cắt thùy phải tuyến giáp. Thể tích khối hồng cầu tăng nhẹ (HCT 47.5%), pH nước tiểu kiềm (7.5).',N'Siêu âm tuyến giáp định kỳ 6 tháng/lần. Ăn uống điều độ, uống nhiều nước.',6,'2023-12-01 10:30:00.0000000',N'COMPLETED',N'https://storage.vnua.edu.vn/health-records/2023/221123-120002940950.pdf');

-- Seed data: dbo.vc_vital_signs
INSERT INTO dbo.vc_vital_signs (record_id,height_cm,weight_kg,bmi,waist_cm,systolic_bp,diastolic_bp,heart_rate_bpm,respiratory_rate,spo2_percent,measured_by,created_at) VALUES
	 (1,163.00,60.00,22.58,78.00,130,90,80,18,98.5,1,'2023-11-22 07:25:00.0000000');

-- Seed data: dbo.vc_internal_medicine_exams
INSERT INTO dbo.vc_internal_medicine_exams (record_id,circulatory_desc,respiratory_desc,digestive_desc,urinary_desc,musculoskeletal_desc,neurological_desc,conclusion,health_class,examining_doctor_id,created_at) VALUES
	 (1,N'Bình thường (Nhịp tim đều, T1-T2 rõ)',N'Bình thường (Rì rào phế nang êm dịu, không rale)',N'Bình thường (Bụng mềm, không chướng, gan lách không sờ thấy)',N'Bình thường (Chạm thận âm tính)',N'Bình thường (Cột sống và các khớp vận động trong giới hạn bình thường)',N'Bình thường (Phản xạ gân xương bình thường)',N'Hiện tại nội khoa ổn định. Có chỉ định làm thêm siêu âm tuyến giáp.',N'Loại II',1,'2023-11-22 08:30:00.0000000');

-- Seed data: dbo.vc_specialist_exams
INSERT INTO dbo.vc_specialist_exams (record_id,specialty_type,vision_left_no_glass,vision_right_no_glass,vision_left_glass,vision_right_glass,upper_jaw,lower_jaw,teeth_formula,ear_left_desc,ear_right_desc,nose_desc,throat_desc,skin_desc,conclusion,health_class,examining_doctor_id,created_at) VALUES
	 (1,N'ENT',NULL,NULL,NULL,NULL,NULL,NULL,NULL,N'Ống tai sạch, màng nhĩ sáng',N'Ống tai sạch, màng nhĩ sáng',N'Niêm mạc mũi hồng, sàn khe hai bên sạch, vách ngăn bình thường',N'Vòm nhẵn, họng tăng sinh tổ chức hạt thành sau, hai dây thanh nhẵn di động bình thường',NULL,N'Hình ảnh nội soi tai mũi họng hiện tại bình thường',N'Loại I',4,'2023-11-24 10:00:00.0000000');

-- Seed data: dbo.vc_diagnostic_reports
INSERT INTO dbo.vc_diagnostic_reports (record_id,modality_type,exam_title,technique_description,findings_data,conclusion,image_urls,reading_doctor_id,approving_doctor_id,performed_at) VALUES
	 (1,N'XRAY',N'Chụp X quang tim phổi thẳng KTS',N'Chụp X quang tim phổi thường quy',N'Hình dạng lồng ngực cân đối. Phổi phải và phổi trái đồng nhất, không thấy hình mờ dạng lưới hay nốt. Khoang màng phổi hai bên không tràn dịch, tràn khí. Trung thất cân đối, bóng tim bình thường.',N'Hình ảnh X quang tim phổi hiện tại không thấy bất thường.',N'https://storage.vnua.edu.vn/xray/2023/16442094_xray.jpg',2,2,'2023-11-22 07:56:00.0000000'),
	 (1,N'ULTRASOUND',N'Siêu âm ổ bụng tổng quát',N'Siêu âm ổ bụng tổng quát qua thành bụng',N'Gan kích thước bình thường, nhu mô đều, tĩnh mạch cửa không giãn. Hệ thống đường mật không giãn, không sỏi. Tụy, lách bình thường. Hai thận kích thước bình thường, đài bể thận không giãn, không sỏi. Bàng quang căng nước tiểu, không sỏi. Không có dịch tự do ổ bụng.',N'Hình ảnh siêu âm ổ bụng hiện tại chưa thấy bất thường.',N'https://storage.vnua.edu.vn/ultrasound/2023/16442094_abdomen.jpg',3,3,'2023-11-24 11:31:00.0000000'),
	 (1,N'ULTRASOUND',N'Siêu âm tuyến giáp',N'Siêu âm tuyến giáp và phần mềm vùng cổ bằng đầu dò phẳng tần số cao (linear)',N'Thùy phải: Đã cắt. Thùy trái: Kích thước bình thường, nhu mô đồng nhất, không thấy khối khu trú dạng nang hoặc đặc. Tuyến mang tai và dưới hàm hai bên đồng nhất. Hạch cổ không thấy.',N'Hình ảnh siêu âm thùy trái tuyến giáp và vùng cổ hiện tại không thấy bất thường. Thùy phải đã cắt.',N'https://storage.vnua.edu.vn/ultrasound/2023/16430550_thyroid.jpg',3,3,'2023-11-24 11:31:00.0000000'),
	 (1,N'ECG',N'Ghi điện tâm đồ vi tính 12 chuyển đạo',N'Ghi điện tâm đồ vi tính 12 chuyển đạo (I-III, aVR, aVL, aVF, V1-V6), không gắng sức',N'Nhịp xoang đều. Tần số tim: 80 lần/phút. Trục điện tim: trung gian. Không thấy tăng gánh nhĩ thất. Không có biến đổi sóng ST, sóng T. Không rối loạn dẫn truyền.',N'Hình ảnh điện tâm đồ hiện tại bình thường.',N'https://storage.vnua.edu.vn/ecg/2023/16442094_ecg.jpg',5,5,'2023-11-23 14:19:00.0000000');

-- Seed data: dbo.vc_health_record_diagnoses
INSERT INTO dbo.vc_health_record_diagnoses (record_id,disease_id,is_primary,diagnosis_note) VALUES
	 (1,3,1,N'Trạng thái sau phẫu thuật cắt thùy phải tuyến giáp'),
	 (1,9,0,N'Tăng sinh tổ chức hạt thành sau họng (Viêm họng hạt)');

-- Seed data: dbo.vc_lab_test_orders
INSERT INTO dbo.vc_lab_test_orders (record_id,service_id,sample_barcode,sample_type,collected_at,received_at,status) VALUES
	 (1,9,N'221123-128002940958',N'MÁU','2023-11-22 07:20:00.0000000','2023-11-22 13:37:00.0000000',N'COMPLETED'),
	 (1,10,N'221123-128002940958',N'NU?C TI?U','2023-11-22 07:20:00.0000000','2023-11-22 13:37:00.0000000',N'COMPLETED');

-- Seed data: dbo.vc_prescriptions
INSERT INTO dbo.vc_prescriptions (record_id,prescribing_doctor_id,doctor_advice,follow_up_date) VALUES
	 (1,6,N'Uống thuốc đúng giờ vào buổi sáng trước ăn 30 phút. Tái khám và siêu âm tuyến giáp định kỳ sau 6 tháng.','2024-05-22');

-- Seed data: dbo.vc_lab_test_results
INSERT INTO dbo.vc_lab_test_results (order_id,indicator_id,result_value,numeric_value,flag,note,created_at) VALUES
	 (1,1,N'5.42',5.4200,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,2,N'16.6',16.6000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,3,N'47.5',47.5000,N'HIGH',N'Tăng','2023-11-22 15:00:00.0000000'),
	 (1,4,N'87.6',87.6000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,5,N'30.6',30.6000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,6,N'34.9',34.9000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,7,N'12.3',12.3000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,8,N'200',200.0000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,9,N'8.2',8.2000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,10,N'0.16',0.1600,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000');
INSERT INTO dbo.vc_lab_test_results (order_id,indicator_id,result_value,numeric_value,flag,note,created_at) VALUES
	 (1,11,N'16.9',16.9000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,12,N'5.9',5.9000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,13,N'62.1',62.1000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,14,N'35.2',35.2000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,15,N'2.7',2.7000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,16,N'24.27',24.2700,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,17,N'25.58',25.5800,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,18,N'22.90',22.9000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,19,N'5.30',5.3000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,20,N'4.10',4.1000,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000');
INSERT INTO dbo.vc_lab_test_results (order_id,indicator_id,result_value,numeric_value,flag,note,created_at) VALUES
	 (1,21,N'90.95',90.9500,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,22,N'403.71',403.7100,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,23,N'0.81',0.8100,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,24,N'4.76',4.7600,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,25,N'1.19',1.1900,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (1,26,N'3.21',3.2100,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (2,27,N'1.010',1.0100,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (2,28,N'7.5',7.5000,N'HIGH',N'Kiềm','2023-11-22 15:00:00.0000000'),
	 (2,29,N'Âm tính',NULL,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (2,30,N'Âm tính',NULL,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000');
INSERT INTO dbo.vc_lab_test_results (order_id,indicator_id,result_value,numeric_value,flag,note,created_at) VALUES
	 (2,31,N'Âm tính',NULL,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (2,32,N'Âm tính',NULL,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (2,33,N'Âm tính',NULL,N'NORMAL',NULL,'2023-11-22 15:00:00.0000000'),
	 (2,34,N'10mg/dL 1+',NULL,N'NORMAL',N'Vết','2023-11-22 15:00:00.0000000');

-- Seed data: dbo.vc_prescription_details
INSERT INTO dbo.vc_prescription_details (prescription_id,medication_id,quantity,dosage_instruction,duration_days) VALUES
	 (1,1,30,N'Uống 1 viên/ngày vào buổi sáng trước khi ăn sáng 30 phút',30),
	 (1,8,60,N'Uống ngày 2 lần, mỗi lần 1 viên sau các bữa ăn chính',30);

-- Đồng bộ cột full_name sang dbo.vc_users theo thiết kế Entity VcUsers.cs hiện tại
UPDATE u
SET u.full_name = s.full_name
FROM dbo.vc_users u
INNER JOIN dbo.vc_staffs s ON u.user_id = s.user_id
WHERE u.full_name IS NULL AND s.full_name IS NOT NULL;

UPDATE u
SET u.full_name = d.full_name
FROM dbo.vc_users u
INNER JOIN dbo.vc_doctors d ON u.user_id = d.user_id
WHERE u.full_name IS NULL AND d.full_name IS NOT NULL;

UPDATE dbo.vc_users
SET full_name = N'Quản trị viên Hệ thống'
WHERE username = 'admin' AND full_name IS NULL;

UPDATE dbo.vc_users
SET full_name = N'Nguyễn Đức Long'
WHERE username = 'longnd' AND full_name IS NULL;
