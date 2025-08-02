-- ============================================================================
-- RTOS Hardware Task Scheduler - Top Level Module
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Top-level entity yang menggabungkan Control Unit dan Datapath
--              untuk membentuk Hardware Task Scheduler yang lengkap
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rtos_package.ALL;

entity rtos_scheduler is
    Port (
        clk                 : in  std_logic;
        rst                 : in  std_logic;
        start               : in  std_logic;
        
        -- Command Interface
        command_in          : in  std_logic_vector(COMMAND_WIDTH-1 downto 0);
        task_id_in          : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        priority_in         : in  std_logic_vector(PRIORITY_WIDTH-1 downto 0);
        
        -- Result Interface
        next_task_id_out    : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        done                : out std_logic;
        error               : out std_logic;
        
        -- Status Outputs (untuk debugging)
        scheduler_busy      : out std_logic;
        tcb_full_status     : out std_logic;
        
        -- DEBUG OUTPUT: Expose TCB array for waveform monitoring
        debug_tcb_array     : out tcb_array_type
    );
end rtos_scheduler;

architecture Structural of rtos_scheduler is
    
    -- Component Declarations
    component control_unit is
        Port (
            clk                 : in  std_logic;
            rst                 : in  std_logic;
            start               : in  std_logic;
            command_in          : in  std_logic_vector(COMMAND_WIDTH-1 downto 0);
            task_id_in          : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            priority_in         : in  std_logic_vector(PRIORITY_WIDTH-1 downto 0);
            task_found          : in  std_logic;
            tcb_full            : in  std_logic;
            arbiter_valid       : in  std_logic;
            tcb_read_enable     : out std_logic;
            tcb_write_enable    : out std_logic;
            tcb_addr_sel        : out std_logic_vector(1 downto 0);
            arbiter_enable      : out std_logic;
            result_latch_enable : out std_logic;
            operation_sel       : out std_logic_vector(COMMAND_WIDTH-1 downto 0);
            done                : out std_logic;
            error               : out std_logic
        );
    end component;
    
    component datapath is
        Port (
            clk                 : in  std_logic;
            rst                 : in  std_logic;
            task_id_in          : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            priority_in         : in  std_logic_vector(PRIORITY_WIDTH-1 downto 0);
            tcb_read_enable     : in  std_logic;
            tcb_write_enable    : in  std_logic;
            tcb_addr_sel        : in  std_logic_vector(1 downto 0);
            arbiter_enable      : in  std_logic;
            result_latch_enable : in  std_logic;
            operation_sel       : in  std_logic_vector(COMMAND_WIDTH-1 downto 0);
            next_task_id_out    : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
            task_found          : out std_logic;
            tcb_full            : out std_logic;
            arbiter_valid       : out std_logic;
            debug_tcb_array     : out tcb_array_type
        );
    end component;
    
    -- Internal signals untuk interconnection antara Control Unit dan Datapath
    signal tcb_read_enable_sig     : std_logic;
    signal tcb_write_enable_sig    : std_logic;
    signal tcb_addr_sel_sig        : std_logic_vector(1 downto 0);
    signal arbiter_enable_sig      : std_logic;
    signal result_latch_enable_sig : std_logic;
    signal operation_sel_sig       : std_logic_vector(COMMAND_WIDTH-1 downto 0);
    
    -- DEBUG: Internal TCB array signal
    signal debug_tcb_array_sig     : tcb_array_type;
    
    signal task_found_sig          : std_logic;
    signal tcb_full_sig            : std_logic;
    signal arbiter_valid_sig       : std_logic;
    
    signal done_sig                : std_logic;
    signal error_sig               : std_logic;
    
begin
    
    -- ========================================================================
    -- STRUCTURAL INSTANTIATIONS
    -- ========================================================================
    
    -- Control Unit Instance
    CONTROL_UNIT_INST: control_unit
        port map (
            clk                 => clk,
            rst                 => rst,
            start               => start,
            command_in          => command_in,
            task_id_in          => task_id_in,
            priority_in         => priority_in,
            task_found          => task_found_sig,
            tcb_full            => tcb_full_sig,
            arbiter_valid       => arbiter_valid_sig,
            tcb_read_enable     => tcb_read_enable_sig,
            tcb_write_enable    => tcb_write_enable_sig,
            tcb_addr_sel        => tcb_addr_sel_sig,
            arbiter_enable      => arbiter_enable_sig,
            result_latch_enable => result_latch_enable_sig,
            operation_sel       => operation_sel_sig,
            done                => done_sig,
            error               => error_sig
        );
    
    -- Datapath Instance
    DATAPATH_INST: datapath
        port map (
            clk                 => clk,
            rst                 => rst,
            task_id_in          => task_id_in,
            priority_in         => priority_in,
            tcb_read_enable     => tcb_read_enable_sig,
            tcb_write_enable    => tcb_write_enable_sig,
            tcb_addr_sel        => tcb_addr_sel_sig,
            arbiter_enable      => arbiter_enable_sig,
            result_latch_enable => result_latch_enable_sig,
            operation_sel       => operation_sel_sig,
            next_task_id_out    => next_task_id_out,
            task_found          => task_found_sig,
            tcb_full            => tcb_full_sig,
            arbiter_valid       => arbiter_valid_sig,
            debug_tcb_array     => debug_tcb_array_sig
        );
    
    -- ========================================================================
    -- OUTPUT ASSIGNMENTS (Dataflow Style)
    -- ========================================================================
    
    -- Primary outputs
    done <= done_sig;
    error <= error_sig;
    
    -- Status outputs untuk debugging
    scheduler_busy <= start and not done_sig and not error_sig;
    tcb_full_status <= tcb_full_sig;
    
    -- DEBUG: Expose TCB array
    debug_tcb_array <= debug_tcb_array_sig;
    
end Structural;
