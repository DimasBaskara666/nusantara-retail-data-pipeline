-- 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
USE NusantaraRetailDW;
GO

-- 2. Menggunakan sintaks modern `CREATE OR ALTER PROCEDURE etl.sp_log_pipeline_run`
CREATE OR ALTER PROCEDURE etl.sp_log_pipeline_run
    @action           VARCHAR(10),          -- Wajib: 'START' atau 'END'
    @batch_id         VARCHAR(50)   = NULL, -- Wajib saat START
    @layer_name       VARCHAR(20)   = NULL, -- Wajib saat START ('BRONZE', 'SILVER', 'GOLD')
    @pipeline_step    VARCHAR(100)  = NULL, -- Wajib saat START (nama proses)
    @run_id           BIGINT        = NULL OUTPUT, -- OUTPUT saat START, input filter saat END
    @status           VARCHAR(20)   = NULL, -- Wajib saat END ('SUCCESS', 'FAILED')
    @rows_read        INT           = 0,
    @rows_written     INT           = 0,
    @rows_quarantined INT           = 0,
    @error_message    NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- 4. Logika ketika @action = 'START':
    -- Mode 1: Buka tiket kerja / catat awal eksekusi
    IF @action = 'START'
    BEGIN
        INSERT INTO etl.pipeline_run (
            batch_id,
            layer_name,
            pipeline_step,
            start_time,
            status
        )
        VALUES (
            @batch_id,
            @layer_name,
            @pipeline_step,
            SYSDATETIME(),
            'RUNNING'
        );

        -- Ambil ID baris yang baru terbentuk dan oper ke parameter output
        SET @run_id = SCOPE_IDENTITY();
    END
    -- 5. Logika ketika @action = 'END'
    -- Mode 2: Tutup tiket kerja / catat akhir eksekusi
    ELSE IF @action = 'END'
    BEGIN
        UPDATE etl.pipeline_run
        SET 
            end_time         = SYSDATETIME(),
            status           = @status,
            rows_read        = @rows_read,
            rows_written     = @rows_written,
            rows_quarantined = @rows_quarantined,
            error_message    = @error_message
        WHERE run_id = @run_id;
    END
END;
GO

-- 6. Di bawah definisi procedure, sertakan blok testing untuk membuktikan cara pakainya
DECLARE @test_run_id BIGINT;

-- Langkah A: Simulasi pipeline mulai jalan
EXEC etl.sp_log_pipeline_run
    @action        = 'START',
    @batch_id      = 'BATCH-TEST-001',
    @layer_name    = 'BRONZE',
    @pipeline_step = 'test_load_step',
    @run_id        = @test_run_id OUTPUT;

-- Verifikasi data saat status RUNNING
SELECT '1. SETELAH START' AS test_phase, * 
FROM etl.pipeline_run 
WHERE run_id = @test_run_id;

-- Langkah B: Simulasi pipeline selesai sukses
EXEC etl.sp_log_pipeline_run
    @action           = 'END',
    @run_id           = @test_run_id,
    @status           = 'SUCCESS',
    @rows_read        = 1000,
    @rows_written     = 950,
    @rows_quarantined = 50,
    @error_message    = NULL;

-- Verifikasi data setelah status SUCCESS
SELECT '2. SETELAH END' AS test_phase, * 
FROM etl.pipeline_run 
WHERE run_id = @test_run_id;
GO
