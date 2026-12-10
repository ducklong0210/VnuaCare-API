-- DROP SCHEMA dbo;

CREATE SCHEMA dbo;
-- VnuaCareDB.dbo.vc_checkup_campaigns definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_checkup_campaigns;

CREATE TABLE VnuaCareDB.dbo.vc_checkup_campaigns (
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


-- VnuaCareDB.dbo.vc_departments definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_departments;

CREATE TABLE VnuaCareDB.dbo.vc_departments (
	department_id int IDENTITY(1,1) NOT NULL,
	department_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	department_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	is_active bit DEFAULT 1 NULL,
	CONSTRAINT PK__vc_depar__C2232422E1F1F295 PRIMARY KEY (department_id),
	CONSTRAINT UQ__vc_depar__EBC3495E7F70CD67 UNIQUE (department_code)
);


-- VnuaCareDB.dbo.vc_disease_catalog definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_disease_catalog;

CREATE TABLE VnuaCareDB.dbo.vc_disease_catalog (
	disease_id int IDENTITY(1,1) NOT NULL,
	icd10_code varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	disease_name_vi nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	disease_name_en varchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	disease_chapter nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_disea__156270659A7E1DDA PRIMARY KEY (disease_id),
	CONSTRAINT UQ__vc_disea__DEC054C640900C2B UNIQUE (icd10_code)
);


-- VnuaCareDB.dbo.vc_lab_indicator_catalog definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_lab_indicator_catalog;

CREATE TABLE VnuaCareDB.dbo.vc_lab_indicator_catalog (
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


-- VnuaCareDB.dbo.vc_medical_services definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_medical_services;

CREATE TABLE VnuaCareDB.dbo.vc_medical_services (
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


-- VnuaCareDB.dbo.vc_medication_catalog definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_medication_catalog;

CREATE TABLE VnuaCareDB.dbo.vc_medication_catalog (
	medication_id int IDENTITY(1,1) NOT NULL,
	medication_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	brand_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	active_ingredient nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	dosage_form nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	unit nvarchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	CONSTRAINT PK__vc_medic__DD94789B6B4A9F59 PRIMARY KEY (medication_id),
	CONSTRAINT UQ__vc_medic__22CC5A7CDD5291A6 UNIQUE (medication_code)
);


-- VnuaCareDB.dbo.vc_specialties definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_specialties;

CREATE TABLE VnuaCareDB.dbo.vc_specialties (
	specialty_id int IDENTITY(1,1) NOT NULL,
	specialty_name nvarchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	specialty_description nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	is_active bit DEFAULT 1 NULL,
	CONSTRAINT PK__vc_speci__A66C2E2A89F3A1D2 PRIMARY KEY (specialty_id)
);


-- VnuaCareDB.dbo.vc_users definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_users;

CREATE TABLE VnuaCareDB.dbo.vc_users (
	user_id int IDENTITY(1,1) NOT NULL,
	username varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	email varchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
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


-- VnuaCareDB.dbo.vc_audit_logs definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_audit_logs;

CREATE TABLE VnuaCareDB.dbo.vc_audit_logs (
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
	CONSTRAINT FK__vc_audit___user___690797E6 FOREIGN KEY (user_id) REFERENCES VnuaCareDB.dbo.vc_users(user_id)
);


-- VnuaCareDB.dbo.vc_doctors definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_doctors;

CREATE TABLE VnuaCareDB.dbo.vc_doctors (
	doctor_id int IDENTITY(1,1) NOT NULL,
	user_id int NULL,
	doctor_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	full_name nvarchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	license_number varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	hospital_name nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT N'Bệnh viện Đa khoa MEDLATEC' NULL,
	specialty_id int NULL,
	CONSTRAINT PK__vc_docto__F39935641F76AF34 PRIMARY KEY (doctor_id),
	CONSTRAINT UQ__vc_docto__A676D50089DE1DD8 UNIQUE (doctor_code),
	CONSTRAINT UQ__vc_docto__B9BE370ECF169F99 UNIQUE (user_id),
	CONSTRAINT FK__vc_doctor__user___65370702 FOREIGN KEY (user_id) REFERENCES VnuaCareDB.dbo.vc_users(user_id),
	CONSTRAINT FK_vc_doctors_specialties FOREIGN KEY (specialty_id) REFERENCES VnuaCareDB.dbo.vc_specialties(specialty_id)
);


-- VnuaCareDB.dbo.vc_staffs definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_staffs;

CREATE TABLE VnuaCareDB.dbo.vc_staffs (
	staff_id int IDENTITY(1,1) NOT NULL,
	user_id int NULL,
	department_id int NOT NULL,
	employee_code varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	full_name nvarchar(150) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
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
	CONSTRAINT FK__vc_staffs__depar__607251E5 FOREIGN KEY (department_id) REFERENCES VnuaCareDB.dbo.vc_departments(department_id),
	CONSTRAINT FK__vc_staffs__user___5F7E2DAC FOREIGN KEY (user_id) REFERENCES VnuaCareDB.dbo.vc_users(user_id)
);


-- VnuaCareDB.dbo.vc_campaign_registrations definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_campaign_registrations;

CREATE TABLE VnuaCareDB.dbo.vc_campaign_registrations (
	registration_id int IDENTITY(1,1) NOT NULL,
	campaign_id int NOT NULL,
	staff_id int NOT NULL,
	scheduled_date date NOT NULL,
	checkin_status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'REGISTERED' NULL,
	checkin_time datetime2 NULL,
	CONSTRAINT PK__vc_campa__22A298F6FBF31805 PRIMARY KEY (registration_id),
	CONSTRAINT FK__vc_campai__campa__7755B73D FOREIGN KEY (campaign_id) REFERENCES VnuaCareDB.dbo.vc_checkup_campaigns(campaign_id),
	CONSTRAINT FK__vc_campai__staff__7849DB76 FOREIGN KEY (staff_id) REFERENCES VnuaCareDB.dbo.vc_staffs(staff_id)
);


-- VnuaCareDB.dbo.vc_health_checkup_records definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_health_checkup_records;

CREATE TABLE VnuaCareDB.dbo.vc_health_checkup_records (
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
	CONSTRAINT FK__vc_health__campa__01D345B0 FOREIGN KEY (campaign_id) REFERENCES VnuaCareDB.dbo.vc_checkup_campaigns(campaign_id),
	CONSTRAINT FK__vc_health__concl__03BB8E22 FOREIGN KEY (concluded_by_doctor_id) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_health__staff__02C769E9 FOREIGN KEY (staff_id) REFERENCES VnuaCareDB.dbo.vc_staffs(staff_id)
);


-- VnuaCareDB.dbo.vc_health_record_diagnoses definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_health_record_diagnoses;

CREATE TABLE VnuaCareDB.dbo.vc_health_record_diagnoses (
	record_diagnosis_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	disease_id int NOT NULL,
	is_primary bit DEFAULT 0 NULL,
	diagnosis_note nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	CONSTRAINT PK__vc_healt__101C4AB893FDD9E7 PRIMARY KEY (record_diagnosis_id),
	CONSTRAINT FK__vc_health__disea__336AA144 FOREIGN KEY (disease_id) REFERENCES VnuaCareDB.dbo.vc_disease_catalog(disease_id),
	CONSTRAINT FK__vc_health__recor__32767D0B FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_internal_medicine_exams definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_internal_medicine_exams;

CREATE TABLE VnuaCareDB.dbo.vc_internal_medicine_exams (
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
	CONSTRAINT FK__vc_intern__exami__0F2D40CE FOREIGN KEY (examining_doctor_id) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_intern__recor__0E391C95 FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_lab_test_orders definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_lab_test_orders;

CREATE TABLE VnuaCareDB.dbo.vc_lab_test_orders (
	order_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	service_id int NULL,
	sample_barcode varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	sample_type varchar(30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	collected_at datetime2 NULL,
	received_at datetime2 NULL,
	status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'PENDING' NULL,
	CONSTRAINT PK__vc_lab_t__46596229C3BD9F68 PRIMARY KEY (order_id),
	CONSTRAINT FK__vc_lab_te__recor__17C286CF FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE,
	CONSTRAINT FK__vc_lab_te__servi__18B6AB08 FOREIGN KEY (service_id) REFERENCES VnuaCareDB.dbo.vc_medical_services(service_id)
);


-- VnuaCareDB.dbo.vc_lab_test_results definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_lab_test_results;

CREATE TABLE VnuaCareDB.dbo.vc_lab_test_results (
	result_id int IDENTITY(1,1) NOT NULL,
	order_id int NOT NULL,
	indicator_id int NOT NULL,
	result_value nvarchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	numeric_value numeric(12,4) NULL,
	flag varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'NORMAL' NULL,
	note nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_lab_t__AFB3C3160A77C4DE PRIMARY KEY (result_id),
	CONSTRAINT FK__vc_lab_te__indic__214BF109 FOREIGN KEY (indicator_id) REFERENCES VnuaCareDB.dbo.vc_lab_indicator_catalog(indicator_id),
	CONSTRAINT FK__vc_lab_te__order__2057CCD0 FOREIGN KEY (order_id) REFERENCES VnuaCareDB.dbo.vc_lab_test_orders(order_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_prescriptions definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_prescriptions;

CREATE TABLE VnuaCareDB.dbo.vc_prescriptions (
	prescription_id int IDENTITY(1,1) NOT NULL,
	record_id int NOT NULL,
	prescribing_doctor_id int NOT NULL,
	doctor_advice nvarchar(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	follow_up_date date NULL,
	CONSTRAINT PK__vc_presc__3EE444F85E6D7C4F PRIMARY KEY (prescription_id),
	CONSTRAINT FK__vc_prescr__presc__3B0BC30C FOREIGN KEY (prescribing_doctor_id) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_prescr__recor__3A179ED3 FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_specialist_exams definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_specialist_exams;

CREATE TABLE VnuaCareDB.dbo.vc_specialist_exams (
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
	CONSTRAINT FK__vc_specia__exami__13F1F5EB FOREIGN KEY (examining_doctor_id) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_specia__recor__12FDD1B2 FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_staff_registered_services definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_staff_registered_services;

CREATE TABLE VnuaCareDB.dbo.vc_staff_registered_services (
	reg_service_id int IDENTITY(1,1) NOT NULL,
	registration_id int NOT NULL,
	service_id int NOT NULL,
	status varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS DEFAULT 'PENDING' NULL,
	CONSTRAINT PK__vc_staff__1E5DEF42FDEFF1D6 PRIMARY KEY (reg_service_id),
	CONSTRAINT FK__vc_staff___regis__7C1A6C5A FOREIGN KEY (registration_id) REFERENCES VnuaCareDB.dbo.vc_campaign_registrations(registration_id) ON DELETE CASCADE,
	CONSTRAINT FK__vc_staff___servi__7D0E9093 FOREIGN KEY (service_id) REFERENCES VnuaCareDB.dbo.vc_medical_services(service_id)
);


-- VnuaCareDB.dbo.vc_vital_signs definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_vital_signs;

CREATE TABLE VnuaCareDB.dbo.vc_vital_signs (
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
	CONSTRAINT FK__vc_vital___measu__09746778 FOREIGN KEY (measured_by) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_vital___recor__0880433F FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_diagnostic_reports definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_diagnostic_reports;

CREATE TABLE VnuaCareDB.dbo.vc_diagnostic_reports (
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
	CONSTRAINT FK__vc_diagno__appro__27F8EE98 FOREIGN KEY (approving_doctor_id) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_diagno__readi__2704CA5F FOREIGN KEY (reading_doctor_id) REFERENCES VnuaCareDB.dbo.vc_doctors(doctor_id),
	CONSTRAINT FK__vc_diagno__recor__2610A626 FOREIGN KEY (record_id) REFERENCES VnuaCareDB.dbo.vc_health_checkup_records(record_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_imaging_attachments definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_imaging_attachments;

CREATE TABLE VnuaCareDB.dbo.vc_imaging_attachments (
	attachment_id int IDENTITY(1,1) NOT NULL,
	report_id int NOT NULL,
	file_url varchar(500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	file_type varchar(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	file_size_bytes bigint NULL,
	caption nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	created_at datetime2 DEFAULT getdate() NULL,
	CONSTRAINT PK__vc_imagi__B74DF4E23F6F6A7C PRIMARY KEY (attachment_id),
	CONSTRAINT FK__vc_imagin__repor__2BC97F7C FOREIGN KEY (report_id) REFERENCES VnuaCareDB.dbo.vc_diagnostic_reports(report_id) ON DELETE CASCADE
);


-- VnuaCareDB.dbo.vc_prescription_details definition

-- Drop table

-- DROP TABLE VnuaCareDB.dbo.vc_prescription_details;

CREATE TABLE VnuaCareDB.dbo.vc_prescription_details (
	detail_id int IDENTITY(1,1) NOT NULL,
	prescription_id int NOT NULL,
	medication_id int NOT NULL,
	quantity int NOT NULL,
	dosage_instruction nvarchar(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	duration_days int NULL,
	CONSTRAINT PK__vc_presc__38E9A224C11CB749 PRIMARY KEY (detail_id),
	CONSTRAINT FK__vc_prescr__medic__3EDC53F0 FOREIGN KEY (medication_id) REFERENCES VnuaCareDB.dbo.vc_medication_catalog(medication_id),
	CONSTRAINT FK__vc_prescr__presc__3DE82FB7 FOREIGN KEY (prescription_id) REFERENCES VnuaCareDB.dbo.vc_prescriptions(prescription_id) ON DELETE CASCADE
);