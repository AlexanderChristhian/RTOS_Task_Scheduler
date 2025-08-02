-- ============================================================================
-- Datapath Module
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Datapath untuk Hardware Task Scheduler menggunakan Structural 
--              Programming dengan instansiasi komponen dan Dataflow Style 
--              untuk multiplexer dan jalur data
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rtos_package.ALL;

entity datapath is
    Port (
        clk                 : in  std_logic;
        rst                 : in  std_logic;
        
        -- Input Data
        task_id_in          : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        priority_in         : in  std_logic_vector(PRIORITY_WIDTH-1 downto 0);
        
        -- Control Signals dari Control Unit
        tcb_read_enable     : in  std_logic;
        tcb_write_enable    : in  std_logic;
        tcb_addr_sel        : in  std_logic_vector(1 downto 0);
        arbiter_enable      : in  std_logic;
        result_latch_enable : in  std_logic;
        operation_sel       : in  std_logic_vector(COMMAND_WIDTH-1 downto 0);
        
        -- Output Data
        next_task_id_out    : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        
        -- Status Signals ke Control Unit
        task_found          : out std_logic;
        tcb_full            : out std_logic;
        arbiter_valid       : out std_logic;
        
        -- DEBUG OUTPUT: Expose TCB array for waveform monitoring
        debug_tcb_array     : out tcb_array_type;
        
        -- DEBUG: Expose read data latch for debugging corruption
        debug_read_latch    : out tcb_record;
        
        -- DEBUG: Additional signals for deep debugging
        debug_tcb_data_out  : out tcb_record;
        debug_tcb_data_in   : out tcb_record;
        debug_memory_addr   : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        debug_read_enable   : out std_logic;
        debug_write_enable  : out std_logic
    );
end datapath;

architecture Structural of datapath is
    
    -- Component Declarations
    component tcb_memory is
        Port (
            clk             : in  std_logic;
            rst             : in  std_logic;
            read_enable     : in  std_logic;
            write_enable    : in  std_logic;
            address         : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            data_in         : in  tcb_record;
            data_out        : out tcb_record;
            all_tcb_out     : out tcb_array_type
        );
    end component;
    
    component scheduler_arbiter is
        Port (
            clk             : in  std_logic;
            rst             : in  std_logic;
            enable          : in  std_logic;
            all_tcb_in      : in  tcb_array_type;
            next_task_id    : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            task_found      : out std_logic;
            valid_out       : out std_logic
        );
    end component;
    
    -- Internal Signals untuk interconnection
    signal tcb_memory_address   : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    signal tcb_data_in          : tcb_record;
    signal tcb_data_out         : tcb_record;
    signal all_tcb_array        : tcb_array_type;
    
    signal arbiter_task_id      : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    signal arbiter_task_found   : std_logic;
    signal arbiter_valid_signal : std_logic;
    
    -- Address generation untuk scanning
    signal scan_counter         : unsigned(TASK_ID_WIDTH-1 downto 0);
    signal empty_slot_found     : std_logic;
    signal empty_slot_address   : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    
    -- CRITICAL FIX: Latch for preserving read data during write operations
    signal tcb_read_data_latch  : tcb_record;
    
    -- Result registers
    signal result_task_id       : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    signal next_task_id_reg     : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    
    -- Task management signals
    signal task_counter         : unsigned(TASK_ID_WIDTH-1 downto 0);
    signal current_task_state   : task_state_type;
    
begin
    
    -- ========================================================================
    -- STRUCTURAL INSTANTIATIONS
    -- ========================================================================
    
    -- TCB Memory Instance
    TCB_MEM_INST: tcb_memory
        port map (
            clk => clk,
            rst => rst,
            read_enable => tcb_read_enable,
            write_enable => tcb_write_enable,
            address => tcb_memory_address,
            data_in => tcb_data_in,
            data_out => tcb_data_out,
            all_tcb_out => all_tcb_array
        );
    
    -- Scheduler Arbiter Instance
    SCHEDULER_ARB_INST: scheduler_arbiter
        port map (
            clk => clk,
            rst => rst,
            enable => arbiter_enable,
            all_tcb_in => all_tcb_array,
            next_task_id => arbiter_task_id,
            task_found => arbiter_task_found,
            valid_out => arbiter_valid_signal
        );
    
    -- ========================================================================
    -- DATAFLOW STYLE MULTIPLEXERS AND DATA ROUTING
    -- ========================================================================
    
    -- Address Multiplexer (Dataflow Style)
    ADDRESS_MUX: process(tcb_addr_sel, task_id_in, scan_counter, empty_slot_address)
    begin
        case tcb_addr_sel is
            when "00" => -- Scan counter for CREATE_TASK
                tcb_memory_address <= std_logic_vector(scan_counter);
            when "01" => -- Direct task ID input for BLOCK/UNBLOCK
                tcb_memory_address <= task_id_in;
            when "10" => -- Empty slot address for CREATE_TASK
                tcb_memory_address <= empty_slot_address;
            when others =>
                tcb_memory_address <= (others => '0');
        end case;
    end process ADDRESS_MUX;
    
    -- CORRECTED: TCB Data Input Multiplexer - Fixed UNBLOCK Priority Preservation
    TCB_DATA_INPUT_MUX: process(operation_sel, task_id_in, priority_in, tcb_data_out, task_counter,
                                tcb_read_enable, tcb_write_enable, tcb_read_data_latch)
        -- Gunakan variabel lokal untuk membangun record secara aman
        variable temp_tcb : tcb_record;  -- Variabel lokal untuk eliminasi race condition
    begin
        -- Initialize to safe defaults
        temp_tcb.task_id  := (others => '0');
        temp_tcb.priority := (others => '0');
        temp_tcb.valid    := '0';
        temp_tcb.state    := TASK_INVALID;

        case operation_sel is
            when CMD_CREATE_TASK =>
                -- CREATE_TASK: Use input parameters
                temp_tcb.task_id  := task_id_in;
                temp_tcb.priority := priority_in;
                temp_tcb.valid    := '1';
                temp_tcb.state    := TASK_READY;

            when CMD_BLOCK_TASK =>
                -- BLOCK_TASK: Preserve existing data, only change state
                if tcb_write_enable = '1' then
                    -- PIPELINE APPROACH: Use data captured from previous cycle
                    temp_tcb := tcb_read_data_latch;    
                    temp_tcb.state := TASK_BLOCKED;     -- Only change state to BLOCKED
                else
                    -- READ PHASE: Keep defaults
                    temp_tcb := tcb_data_out;  -- For consistency
                end if;
                
            when CMD_UNBLOCK_TASK =>
                -- UNBLOCK_TASK: Preserve existing data, only change state
                -- CRITICAL: priority_in is COMPLETELY IGNORED for UNBLOCK
                if tcb_write_enable = '1' then
                    -- PIPELINE APPROACH: Use data captured from previous cycle
                    temp_tcb := tcb_read_data_latch;    
                    temp_tcb.state := TASK_READY;       -- Only change state to READY
                else
                    -- READ PHASE: Use existing data from memory
                    temp_tcb := tcb_data_out;
                end if;

            when others =>
                -- Keep safe defaults already set above
                null;
        end case;

        -- Final assignment - eliminasi race condition
        tcb_data_in <= temp_tcb;
    end process TCB_DATA_INPUT_MUX;
    
    -- ========================================================================
    -- CRITICAL FIX: DELAYED PIPELINE READ DATA REGISTER 
    -- Capture read data TWO cycles after read to ensure memory has time to respond
    -- ========================================================================
    PIPELINE_READ_REGISTER: process(clk)
        variable read_enable_delayed : std_logic := '0';
    begin
        if rising_edge(clk) then
            if rst = '1' then
                -- Initialize with KNOWN GOOD VALUES for debugging
                tcb_read_data_latch.task_id <= "0010";    -- Task 2 ID
                tcb_read_data_latch.priority <= "1010";   -- Priority 10
                tcb_read_data_latch.valid <= '1';
                tcb_read_data_latch.state <= TASK_READY;
                read_enable_delayed := '0';
            else
                -- TWO-STAGE PIPELINE: Wait one extra cycle for memory to respond
                if read_enable_delayed = '1' then
                    -- Latch data one cycle AFTER read_enable was active
                    tcb_read_data_latch <= tcb_data_out;
                end if;
                
                -- Update the delayed flag
                read_enable_delayed := tcb_read_enable;
            end if;
        end if;
    end process PIPELINE_READ_REGISTER;
    
    -- ========================================================================
    -- BEHAVIORAL PROCESSES FOR COUNTERS AND CONTROL
    -- ========================================================================
    
    -- Scan Counter untuk mencari slot kosong (Behavioral Style)
    SCAN_COUNTER_PROCESS: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                scan_counter <= (others => '0');
                empty_slot_found <= '0';
                empty_slot_address <= (others => '0');
            elsif operation_sel = CMD_CREATE_TASK and tcb_read_enable = '1' then
                if tcb_data_out.valid = '0' then
                    -- Found empty slot
                    empty_slot_found <= '1';
                    empty_slot_address <= std_logic_vector(scan_counter);
                else
                    -- Continue scanning
                    if scan_counter < MAX_TASKS-1 then
                        scan_counter <= scan_counter + 1;
                    else
                        -- TCB is full
                        empty_slot_found <= '0';
                        scan_counter <= (others => '0');
                    end if;
                end if;
            else
                scan_counter <= (others => '0');
                empty_slot_found <= '0';
            end if;
        end if;
    end process SCAN_COUNTER_PROCESS;
    
    -- Task Counter untuk auto-assignment task ID (Behavioral Style)
    TASK_COUNTER_PROCESS: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                task_counter <= (others => '0');
            elsif operation_sel = CMD_CREATE_TASK and tcb_write_enable = '1' then
                if task_counter < MAX_TASKS-1 then
                    task_counter <= task_counter + 1;
                else
                    task_counter <= (others => '0');  -- Wrap around
                end if;
            end if;
        end if;
    end process TASK_COUNTER_PROCESS;
    
    -- Result Latch Process (Behavioral Style)
    RESULT_LATCH_PROCESS: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                result_task_id <= (others => '0');
                next_task_id_reg <= (others => '0');
            elsif result_latch_enable = '1' then
                -- FIXED: Only latch result during SCHEDULE operations
                -- tcb_write_enable removed to prevent corruption during BLOCK/UNBLOCK
                result_task_id <= arbiter_task_id;
                next_task_id_reg <= arbiter_task_id;
            end if;
        end if;
    end process RESULT_LATCH_PROCESS;
    
    -- ========================================================================
    -- OUTPUT ASSIGNMENTS (Dataflow Style)
    -- ========================================================================
    
    -- Output task ID
    next_task_id_out <= next_task_id_reg;
    
    -- Status signals
    task_found <= '1' when (operation_sel = CMD_CREATE_TASK and tcb_data_out.valid = '0') or
                           ((operation_sel = CMD_BLOCK_TASK or operation_sel = CMD_UNBLOCK_TASK) and 
                            tcb_data_out.valid = '1' and tcb_data_out.task_id = task_id_in) else '0';
    
    -- TCB Full detection (Dataflow Style)
    TCB_FULL_DETECT: process(all_tcb_array)
        variable full_count : integer range 0 to MAX_TASKS;
    begin
        full_count := 0;
        for i in 0 to MAX_TASKS-1 loop
            if all_tcb_array(i).valid = '1' then
                full_count := full_count + 1;
            end if;
        end loop;
        
        if full_count = MAX_TASKS then
            tcb_full <= '1';
        else
            tcb_full <= '0';
        end if;
    end process TCB_FULL_DETECT;
    
    -- Arbiter valid signal passthrough
    arbiter_valid <= arbiter_valid_signal;
    
    -- DEBUG: Expose TCB array for monitoring
    debug_tcb_array <= all_tcb_array;
    
    -- DEBUG: Expose read data latch for debugging
    debug_read_latch <= tcb_read_data_latch;
    
    -- DEBUG: Expose additional signals for deep debugging
    debug_tcb_data_out <= tcb_data_out;
    debug_tcb_data_in <= tcb_data_in;
    debug_memory_addr <= tcb_memory_address;
    debug_read_enable <= tcb_read_enable;
    debug_write_enable <= tcb_write_enable;
    
end Structural;
