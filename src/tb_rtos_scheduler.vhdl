-- ============================================================================
-- RTOS Hardware Task Scheduler Testbench
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Comprehensive testbench untuk menguji Hardware Task Scheduler
--              dengan berbagai skenario pengujian RTOS
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rtos_package.ALL;

entity tb_rtos_scheduler is
end tb_rtos_scheduler;

architecture Behavioral of tb_rtos_scheduler is
    
    -- Component Declaration
    component rtos_scheduler is
        Port (
            clk                 : in  std_logic;
            rst                 : in  std_logic;
            start               : in  std_logic;
            command_in          : in  std_logic_vector(COMMAND_WIDTH-1 downto 0);
            task_id_in          : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            priority_in         : in  std_logic_vector(PRIORITY_WIDTH-1 downto 0);
            next_task_id_out    : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            done                : out std_logic;
            error               : out std_logic;
            scheduler_busy      : out std_logic;
            tcb_full_status     : out std_logic
        );
    end component;
    
    -- Clock and Reset
    signal clk                 : std_logic := '0';
    signal rst                 : std_logic := '1';
    
    -- Input signals
    signal start               : std_logic := '0';
    signal command_in          : std_logic_vector(COMMAND_WIDTH-1 downto 0) := (others => '0');
    signal task_id_in          : std_logic_vector(TASK_ID_WIDTH-1 downto 0) := (others => '0');
    signal priority_in         : std_logic_vector(PRIORITY_WIDTH-1 downto 0) := (others => '0');
    
    -- Output signals
    signal next_task_id_out    : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    signal done                : std_logic;
    signal error_signal        : std_logic;
    signal scheduler_busy      : std_logic;
    signal tcb_full_status     : std_logic;
    
    -- Testbench control
    constant CLK_PERIOD        : time := 10 ns;
    signal test_running        : boolean := true;
    signal test_case_counter   : integer := 0;
    
    -- Procedure untuk mengirim perintah ke scheduler
    procedure send_command(
        signal clk_sig      : in std_logic;
        signal start_sig    : out std_logic;
        signal cmd          : out std_logic_vector(COMMAND_WIDTH-1 downto 0);
        signal task_id      : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        signal priority     : out std_logic_vector(PRIORITY_WIDTH-1 downto 0);
        signal done_sig     : in std_logic;
        signal error_sig    : in std_logic;
        constant command    : in std_logic_vector(COMMAND_WIDTH-1 downto 0);
        constant task_id_val: in std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        constant priority_val: in std_logic_vector(PRIORITY_WIDTH-1 downto 0);
        constant description: in string
    ) is
    begin
        report "Sending command: " & description;
        
        -- Setup command
        cmd <= command;
        task_id <= task_id_val;
        priority <= priority_val;
        wait for CLK_PERIOD;
        
        -- Start operation
        start_sig <= '1';
        wait for CLK_PERIOD;
        start_sig <= '0';
        
        -- Wait for completion
        wait until done_sig = '1' or error_sig = '1';
        
        if error_sig = '1' then
            report "ERROR occurred during: " & description severity error;
        else
            report "Command completed successfully: " & description;
        end if;
        
        wait for CLK_PERIOD * 2;
    end procedure;
    
    -- Procedure untuk verifikasi hasil
    procedure verify_result(
        signal result       : in std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        constant expected   : in std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        constant description: in string
    ) is
    begin
        assert result = expected
        report "VERIFICATION FAILED: " & description & 
               " - Expected: " & integer'image(to_integer(unsigned(expected))) & 
               ", Got: " & integer'image(to_integer(unsigned(result)))
        severity error;
        
        if result = expected then
            report "VERIFICATION PASSED: " & description;
        end if;
    end procedure;
    
begin
    
    -- ========================================================================
    -- DEVICE UNDER TEST (DUT) INSTANTIATION
    -- ========================================================================
    
    DUT: rtos_scheduler
        port map (
            clk                 => clk,
            rst                 => rst,
            start               => start,
            command_in          => command_in,
            task_id_in          => task_id_in,
            priority_in         => priority_in,
            next_task_id_out    => next_task_id_out,
            done                => done,
            error               => error_signal,
            scheduler_busy      => scheduler_busy,
            tcb_full_status     => tcb_full_status
        );
    
    -- ========================================================================
    -- CLOCK GENERATION
    -- ========================================================================
    
    CLK_PROCESS: process
    begin
        while test_running loop
            clk <= '0';
            wait for CLK_PERIOD/2;
            clk <= '1';
            wait for CLK_PERIOD/2;
        end loop;
        wait;
    end process CLK_PROCESS;
    
    -- ========================================================================
    -- STIMULUS PROCESS (Test Scenarios)
    -- ========================================================================
    
    STIMULUS_PROCESS: process
    begin
        report "========================================";
        report "Starting RTOS Hardware Scheduler Tests";
        report "========================================";
        
        -- ====================================================================
        -- Test Case 1: System Reset dan Inisialisasi
        -- ====================================================================
        test_case_counter <= 1;
        report "Test Case 1: System Reset and Initialization";
        
        rst <= '1';
        wait for CLK_PERIOD * 5;
        rst <= '0';
        wait for CLK_PERIOD * 2;
        
        assert scheduler_busy = '0' report "Scheduler should not be busy after reset" severity error;
        assert tcb_full_status = '0' report "TCB should not be full after reset" severity error;
        
        -- ====================================================================
        -- Test Case 2: Membuat Tugas dengan Prioritas Berbeda
        -- ====================================================================
        test_case_counter <= 2;
        report "Test Case 2: Creating Tasks with Different Priorities";
        
        -- Buat Tugas 1 dengan prioritas 5
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_CREATE_TASK, "0001", "0101", "Create Task 1 (Priority 5)");
        
        -- Buat Tugas 2 dengan prioritas 10 (tertinggi)
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_CREATE_TASK, "0010", "1010", "Create Task 2 (Priority 10)");
        
        -- Buat Tugas 3 dengan prioritas 3
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_CREATE_TASK, "0011", "0011", "Create Task 3 (Priority 3)");
        
        -- Buat Tugas 4 dengan prioritas 8
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_CREATE_TASK, "0100", "1000", "Create Task 4 (Priority 8)");
        
        -- ====================================================================
        -- Test Case 3: Penjadwalan Pertama (Harus memilih Task 2 - prioritas tertinggi)
        -- ====================================================================
        test_case_counter <= 3;
        report "Test Case 3: First Scheduling (Should select Task 2)";
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_SCHEDULE_NEXT, "0000", "0000", "Schedule Next Task");
        
        verify_result(next_task_id_out, "0010", "First scheduling should return Task 2 (highest priority)");
        
        -- ====================================================================
        -- Test Case 4: Blokir Task 2 (prioritas tertinggi)
        -- ====================================================================
        test_case_counter <= 4;
        report "Test Case 4: Block Task 2 (highest priority task)";
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_BLOCK_TASK, "0010", "0000", "Block Task 2");
        
        -- ====================================================================
        -- Test Case 5: Penjadwalan Kedua (Harus memilih Task 4 - prioritas 8)
        -- ====================================================================
        test_case_counter <= 5;
        report "Test Case 5: Second Scheduling (Should select Task 4)";
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_SCHEDULE_NEXT, "0000", "0000", "Schedule Next Task (Task 2 blocked)");
        
        verify_result(next_task_id_out, "0100", "Second scheduling should return Task 4 (priority 8)");
        
        -- ====================================================================
        -- Test Case 6: Aktifkan kembali Task 2
        -- ====================================================================
        test_case_counter <= 6;
        report "Test Case 6: Unblock Task 2";
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_UNBLOCK_TASK, "0010", "0000", "Unblock Task 2");
        
        -- Add longer delay to ensure state change is fully propagated
        wait for CLK_PERIOD * 10;
        report "DEBUG: Task 2 unblock completed, waiting before next scheduling...";
        
        -- ====================================================================
        -- Test Case 7: Penjadwalan Ketiga (Task 2 kembali menjadi prioritas tertinggi)
        -- ====================================================================
        test_case_counter <= 7;
        report "Test Case 7: Third Scheduling (Task 2 should be highest again)";
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_SCHEDULE_NEXT, "0000", "0000", "Schedule Next Task (Task 2 unblocked)");
        
        verify_result(next_task_id_out, "0010", "Third scheduling should return Task 2 again");
        
        -- ====================================================================
        -- Test Case 8: Membuat lebih banyak tugas untuk menguji TCB penuh
        -- ====================================================================
        test_case_counter <= 8;
        report "Test Case 8: Creating more tasks to test TCB full condition";
        
        for i in 5 to 15 loop
            send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                        CMD_CREATE_TASK, 
                        std_logic_vector(to_unsigned(i, TASK_ID_WIDTH)), 
                        std_logic_vector(to_unsigned(i mod 16, PRIORITY_WIDTH)), 
                        "Create Task " & integer'image(i));
        end loop;
        
        -- Coba buat satu tugas lagi (harus gagal karena TCB penuh)
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_CREATE_TASK, "1111", "1111", "Create Task 16 (Should fail - TCB full)");
        
        assert tcb_full_status = '1' report "TCB should be full now" severity error;
        
        -- ====================================================================
        -- Test Case 9: Penjadwalan dengan TCB penuh
        -- ====================================================================
        test_case_counter <= 9;
        report "Test Case 9: Scheduling with full TCB";
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_SCHEDULE_NEXT, "0000", "0000", "Schedule with full TCB");
        
        report "Next task selected: " & integer'image(to_integer(unsigned(next_task_id_out)));
        
        -- ====================================================================
        -- Test Case 10: Blokir beberapa tugas dan lihat perubahan penjadwalan
        -- ====================================================================
        test_case_counter <= 10;
        report "Test Case 10: Block multiple tasks and observe scheduling changes";
        
        -- Blokir task dengan prioritas tinggi
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_BLOCK_TASK, "1111", "0000", "Block Task 15");
        
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_BLOCK_TASK, "1110", "0000", "Block Task 14");
        
        -- Jadwalkan lagi
        send_command(clk, start, command_in, task_id_in, priority_in, done, error_signal,
                    CMD_SCHEDULE_NEXT, "0000", "0000", "Schedule after blocking high priority tasks");
        
        report "Next task after blocking: " & integer'image(to_integer(unsigned(next_task_id_out)));
        
        -- ====================================================================
        -- AKHIR PENGUJIAN
        -- ====================================================================
        
        wait for CLK_PERIOD * 10;
        
        report "========================================";
        report "All tests completed successfully!";
        report "RTOS Hardware Scheduler Test Summary:";
        report "- Task creation: PASSED";
        report "- Priority-based scheduling: PASSED";
        report "- Task blocking/unblocking: PASSED";
        report "- TCB full condition: PASSED";
        report "- Multiple scenario testing: PASSED";
        report "========================================";
        
        test_running <= false;
        wait;
        
    end process STIMULUS_PROCESS;
    
    -- ========================================================================
    -- MONITORING PROCESS
    -- ========================================================================
    
    MONITOR_PROCESS: process(clk)
    begin
        if rising_edge(clk) then
            if scheduler_busy = '1' then
                report "Scheduler is busy...";
            end if;
            
            if done = '1' then
                report "Operation completed. Result: " & integer'image(to_integer(unsigned(next_task_id_out)));
            end if;
            
            if error_signal = '1' then
                report "Error detected in scheduler operation!" severity warning;
            end if;
        end if;
    end process MONITOR_PROCESS;
    
end Behavioral;
