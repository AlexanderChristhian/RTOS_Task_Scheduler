-- ============================================================================
-- RTOS Hardware Task Scheduler Package
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Package berisi definisi tipe data, konstanta, dan utility 
--              functions untuk Hardware Task Scheduler RTOS
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

package rtos_package is
    
    -- Konstanta Konfigurasi Sistem
    constant MAX_TASKS          : integer := 16;  -- Maksimum 16 tugas
    constant TASK_ID_WIDTH      : integer := 4;   -- 4 bit untuk Task ID (0-15)
    constant PRIORITY_WIDTH     : integer := 4;   -- 4 bit untuk prioritas (0-15)
    constant COMMAND_WIDTH      : integer := 3;   -- 3 bit untuk perintah
    constant MICROCODE_ADDR_WIDTH : integer := 4; -- 4 bit untuk alamat mikroprogram
    constant MICROCODE_DATA_WIDTH : integer := 8; -- 8 bit untuk data mikroprogram
    
    -- Task State Definitions
    type task_state_type is (
        TASK_INVALID,   -- 00: Slot kosong/tidak valid
        TASK_READY,     -- 01: Siap untuk dijalankan
        TASK_RUNNING,   -- 10: Sedang berjalan
        TASK_BLOCKED    -- 11: Diblokir/menunggu
    );
    
    -- Task Control Block Record
    type tcb_record is record
        task_id     : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        state       : task_state_type;
        priority    : std_logic_vector(PRIORITY_WIDTH-1 downto 0);
        valid       : std_logic;  -- Flag untuk menandai apakah TCB ini valid
    end record;
    
    -- Array dari TCB untuk menyimpan semua tugas
    type tcb_array_type is array (0 to MAX_TASKS-1) of tcb_record;
    
    -- Command Definitions
    constant CMD_NOP            : std_logic_vector(COMMAND_WIDTH-1 downto 0) := "000";
    constant CMD_CREATE_TASK    : std_logic_vector(COMMAND_WIDTH-1 downto 0) := "001";
    constant CMD_BLOCK_TASK     : std_logic_vector(COMMAND_WIDTH-1 downto 0) := "010";
    constant CMD_UNBLOCK_TASK   : std_logic_vector(COMMAND_WIDTH-1 downto 0) := "011";
    constant CMD_SCHEDULE_NEXT  : std_logic_vector(COMMAND_WIDTH-1 downto 0) := "100";
    constant CMD_DELETE_TASK    : std_logic_vector(COMMAND_WIDTH-1 downto 0) := "101";
    
    -- Microcode Control Signals
    type microcode_signals is record
        tcb_read_enable     : std_logic;
        tcb_write_enable    : std_logic;
        tcb_addr_sel        : std_logic_vector(1 downto 0);  -- 00: from counter, 01: from input, 10: from arbiter
        arbiter_enable      : std_logic;
        result_latch_enable : std_logic;
        next_micropc        : std_logic_vector(MICROCODE_ADDR_WIDTH-1 downto 0);
        branch_condition    : std_logic_vector(1 downto 0);  -- 00: no branch, 01: if found, 10: if not found
    end record;
    
    -- Microcode ROM Type
    type microcode_rom_type is array (0 to 2**MICROCODE_ADDR_WIDTH-1) of microcode_signals;
    
    -- Status Signals
    type status_signals is record
        task_found      : std_logic;
        tcb_full        : std_logic;
        operation_done  : std_logic;
    end record;
    
    -- Utility Functions
    function task_state_to_slv(state : task_state_type) return std_logic_vector;
    function slv_to_task_state(slv : std_logic_vector(1 downto 0)) return task_state_type;
    function get_highest_priority_index(tcb_array : tcb_array_type) return integer;
    function is_tcb_array_full(tcb_array : tcb_array_type) return boolean;
    function find_task_index(tcb_array : tcb_array_type; task_id : std_logic_vector) return integer;
    
    -- Microcode ROM Initialization
    function init_microcode_rom return microcode_rom_type;
    
end package rtos_package;

package body rtos_package is
    
    -- Convert Task State to Standard Logic Vector
    function task_state_to_slv(state : task_state_type) return std_logic_vector is
    begin
        case state is
            when TASK_INVALID => return "00";
            when TASK_READY   => return "01";
            when TASK_RUNNING => return "10";
            when TASK_BLOCKED => return "11";
            when others       => return "00";
        end case;
    end function;
    
    -- Convert Standard Logic Vector to Task State
    function slv_to_task_state(slv : std_logic_vector(1 downto 0)) return task_state_type is
    begin
        case slv is
            when "00"   => return TASK_INVALID;
            when "01"   => return TASK_READY;
            when "10"   => return TASK_RUNNING;
            when "11"   => return TASK_BLOCKED;
            when others => return TASK_INVALID;
        end case;
    end function;
    
    -- Mencari index tugas dengan prioritas tertinggi yang berstatus READY
    function get_highest_priority_index(tcb_array : tcb_array_type) return integer is
        variable highest_priority : integer := -1;
        variable highest_index : integer := -1;
    begin
        for i in 0 to MAX_TASKS-1 loop
            if tcb_array(i).valid = '1' and tcb_array(i).state = TASK_READY then
                if highest_priority = -1 or to_integer(unsigned(tcb_array(i).priority)) > highest_priority then
                    highest_priority := to_integer(unsigned(tcb_array(i).priority));
                    highest_index := i;
                end if;
            end if;
        end loop;
        return highest_index;
    end function;
    
    -- Cek apakah TCB array sudah penuh
    function is_tcb_array_full(tcb_array : tcb_array_type) return boolean is
    begin
        for i in 0 to MAX_TASKS-1 loop
            if tcb_array(i).valid = '0' then
                return false;
            end if;
        end loop;
        return true;
    end function;
    
    -- Mencari index dari task ID tertentu
    function find_task_index(tcb_array : tcb_array_type; task_id : std_logic_vector) return integer is
    begin
        for i in 0 to MAX_TASKS-1 loop
            if tcb_array(i).valid = '1' and tcb_array(i).task_id = task_id then
                return i;
            end if;
        end loop;
        return -1; -- Not found
    end function;
    
    -- Initialize Microcode ROM dengan program untuk setiap perintah
    function init_microcode_rom return microcode_rom_type is
        variable rom : microcode_rom_type;
    begin
        -- Initialize all to NOP
        for i in 0 to 2**MICROCODE_ADDR_WIDTH-1 loop
            rom(i).tcb_read_enable := '0';
            rom(i).tcb_write_enable := '0';
            rom(i).tcb_addr_sel := "00";
            rom(i).arbiter_enable := '0';
            rom(i).result_latch_enable := '0';
            rom(i).next_micropc := (others => '0');
            rom(i).branch_condition := "00";
        end loop;
        
        -- SCHEDULE_NEXT Microprogram (Address 0-3)
        -- Step 0: Enable arbiter to scan all TCBs
        rom(0).arbiter_enable := '1';
        rom(0).next_micropc := "0001";
        
        -- Step 1: Wait for arbiter to complete
        rom(1).arbiter_enable := '1';
        rom(1).next_micropc := "0010";
        rom(1).branch_condition := "01"; -- Branch if arbiter found valid task
        
        -- Step 2: Latch the result
        rom(2).result_latch_enable := '1';
        rom(2).next_micropc := "0011";
        
        -- Step 3: Done
        rom(3).next_micropc := "0000";
        
        -- CREATE_TASK Microprogram (Address 4-7)
        -- Step 0: Check if task ID slot is available
        rom(4).tcb_read_enable := '1';
        rom(4).tcb_addr_sel := "01";  -- Use input task_id
        rom(4).next_micropc := "0101";
        rom(4).branch_condition := "10"; -- Branch if task NOT found (slot available) or TCB full
        
        -- Step 1: Write new task to slot
        rom(5).tcb_write_enable := '1';
        rom(5).tcb_addr_sel := "01";  -- Use input task_id
        rom(5).next_micropc := "0110";
        
        -- Step 2: Done
        rom(6).next_micropc := "0000";
        
        -- BLOCK_TASK Microprogram (Address 8-11) - CORRECTED VERSION  
        -- Step 0: Read task data and verify it exists
        rom(8).tcb_read_enable := '1';
        rom(8).tcb_addr_sel := "01";  -- Use task_id directly as address
        rom(8).next_micropc := "1001";
        rom(8).branch_condition := "01"; -- Branch if task found and valid
        
        -- Step 1: Write the BLOCKED state immediately after read
        rom(9).tcb_write_enable := '1';
        rom(9).tcb_addr_sel := "01";  -- Same address for consistency
        rom(9).next_micropc := "0000"; -- Return to idle - operation complete
        
        -- Step 2: Unused (reserved for future expansion)
        rom(10).next_micropc := "0000";
        
        -- UNBLOCK_TASK Microprogram (Address 12-15) - CORRECTED VERSION
        -- Step 0: Read task data and verify it exists
        rom(12).tcb_read_enable := '1';
        rom(12).tcb_addr_sel := "01";  -- Use task_id directly as address
        rom(12).next_micropc := "1101";
        rom(12).branch_condition := "01"; -- Branch if task found and valid
        
        -- Step 1: Write the READY state immediately after read
        rom(13).tcb_write_enable := '1';
        rom(13).tcb_addr_sel := "01";  -- Same address for consistency
        rom(13).next_micropc := "0000"; -- Return to idle - operation complete
        
        -- Step 2: Unused (reserved for future expansion)
        rom(14).next_micropc := "0000";
        
        return rom;
    end function;
    
end package body rtos_package;
