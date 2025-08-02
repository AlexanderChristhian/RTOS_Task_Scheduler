-- ============================================================================
-- Scheduler Arbiter Module
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Logika arbitrasi untuk mencari tugas dengan prioritas tertinggi
--              Implementasi menggunakan Dataflow Style dengan for-generate
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rtos_package.ALL;

entity scheduler_arbiter is
    Port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        enable          : in  std_logic;
        
        -- Input: Semua TCB dari memory
        all_tcb_in      : in  tcb_array_type;
        
        -- Output: Task ID dengan prioritas tertinggi
        next_task_id    : out std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        task_found      : out std_logic;
        valid_out       : out std_logic
    );
end scheduler_arbiter;

architecture Dataflow of scheduler_arbiter is
    
    -- Internal signals untuk priority comparison tree
    type priority_array_type is array (0 to MAX_TASKS-1) of integer;
    type task_id_array_type is array (0 to MAX_TASKS-1) of std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    
    signal ready_priorities : priority_array_type;
    signal ready_task_ids   : task_id_array_type;
    signal ready_valid      : std_logic_vector(MAX_TASKS-1 downto 0);
    
    -- Tree comparison signals (for parallel comparison)
    type comparison_tree_level is array (0 to MAX_TASKS-1) of integer;
    type task_id_tree_level is array (0 to MAX_TASKS-1) of std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    type valid_tree_level is array (0 to MAX_TASKS-1) of std_logic;
    
    signal level0_priorities : comparison_tree_level;
    signal level0_task_ids   : task_id_tree_level;
    signal level0_valid      : valid_tree_level;
    
    signal level1_priorities : comparison_tree_level;
    signal level1_task_ids   : task_id_tree_level;
    signal level1_valid      : valid_tree_level;
    
    signal level2_priorities : comparison_tree_level;
    signal level2_task_ids   : task_id_tree_level;
    signal level2_valid      : valid_tree_level;
    
    signal level3_priorities : comparison_tree_level;
    signal level3_task_ids   : task_id_tree_level;
    signal level3_valid      : valid_tree_level;
    
    signal final_priority    : integer;
    signal final_task_id     : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    signal final_valid       : std_logic;
    
    -- Internal signals untuk output (untuk mengatasi masalah 'out' tidak bisa dibaca)
    signal next_task_id_reg  : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    signal task_found_reg    : std_logic;
    signal valid_out_reg     : std_logic;
    
begin
    
    -- ========================================================================
    -- ENHANCED TOURNAMENT-STYLE PRIORITY ARBITRATION ALGORITHM
    -- This implements a highly optimized parallel comparison tree that
    -- determines the highest priority task in O(log n) hardware depth
    -- ========================================================================
    
    -- Enhanced ready task extraction with priority pre-computation
    READY_TASK_EXTRACT: for i in 0 to MAX_TASKS-1 generate
        -- Pre-compute ready condition for better timing
        ready_valid(i) <= '1' when (all_tcb_in(i).valid = '1' and all_tcb_in(i).state = TASK_READY) else '0';
        
        -- Use priority boosting for better comparison - multiply by 16 and add task_id as tiebreaker
        ready_priorities(i) <= (to_integer(unsigned(all_tcb_in(i).priority)) * 16 + i) 
                              when ready_valid(i) = '1' 
                              else -1;
        ready_task_ids(i) <= all_tcb_in(i).task_id;
    end generate READY_TASK_EXTRACT;
    
    -- Level 0: Initial comparison tree (parallel comparison using for-generate)
    LEVEL0_COMPARISON: for i in 0 to MAX_TASKS-1 generate
        level0_priorities(i) <= ready_priorities(i);
        level0_task_ids(i) <= ready_task_ids(i);
        level0_valid(i) <= ready_valid(i);
    end generate LEVEL0_COMPARISON;
    
    -- Level 1: Compare pairs (8 comparisons for 16 tasks)
    LEVEL1_COMPARISON: for i in 0 to (MAX_TASKS/2)-1 generate
        level1_priorities(i) <= level0_priorities(i*2) when 
                                (level0_valid(i*2) = '1' and 
                                 (level0_valid(i*2+1) = '0' or level0_priorities(i*2) >= level0_priorities(i*2+1)))
                                else level0_priorities(i*2+1);
        
        level1_task_ids(i) <= level0_task_ids(i*2) when 
                              (level0_valid(i*2) = '1' and 
                               (level0_valid(i*2+1) = '0' or level0_priorities(i*2) >= level0_priorities(i*2+1)))
                              else level0_task_ids(i*2+1);
        
        level1_valid(i) <= level0_valid(i*2) or level0_valid(i*2+1);
    end generate LEVEL1_COMPARISON;
    
    -- Level 2: Compare pairs of level 1 results (4 comparisons)
    LEVEL2_COMPARISON: for i in 0 to (MAX_TASKS/4)-1 generate
        level2_priorities(i) <= level1_priorities(i*2) when 
                                (level1_valid(i*2) = '1' and 
                                 (level1_valid(i*2+1) = '0' or level1_priorities(i*2) >= level1_priorities(i*2+1)))
                                else level1_priorities(i*2+1);
        
        level2_task_ids(i) <= level1_task_ids(i*2) when 
                              (level1_valid(i*2) = '1' and 
                               (level1_valid(i*2+1) = '0' or level1_priorities(i*2) >= level1_priorities(i*2+1)))
                              else level1_task_ids(i*2+1);
        
        level2_valid(i) <= level1_valid(i*2) or level1_valid(i*2+1);
    end generate LEVEL2_COMPARISON;
    
    -- Level 3: Compare pairs of level 2 results (2 comparisons)
    LEVEL3_COMPARISON: for i in 0 to (MAX_TASKS/8)-1 generate
        level3_priorities(i) <= level2_priorities(i*2) when 
                                (level2_valid(i*2) = '1' and 
                                 (level2_valid(i*2+1) = '0' or level2_priorities(i*2) >= level2_priorities(i*2+1)))
                                else level2_priorities(i*2+1);
        
        level3_task_ids(i) <= level2_task_ids(i*2) when 
                              (level2_valid(i*2) = '1' and 
                               (level2_valid(i*2+1) = '0' or level2_priorities(i*2) >= level2_priorities(i*2+1)))
                              else level2_task_ids(i*2+1);
        
        level3_valid(i) <= level2_valid(i*2) or level2_valid(i*2+1);
    end generate LEVEL3_COMPARISON;
    
    -- Final comparison (1 comparison for final result)
    final_priority <= level3_priorities(0) when 
                      (level3_valid(0) = '1' and 
                       (level3_valid(1) = '0' or level3_priorities(0) >= level3_priorities(1)))
                      else level3_priorities(1);
    
    final_task_id <= level3_task_ids(0) when 
                     (level3_valid(0) = '1' and 
                      (level3_valid(1) = '0' or level3_priorities(0) >= level3_priorities(1)))
                     else level3_task_ids(1);
    
    final_valid <= level3_valid(0) or level3_valid(1);
    
    -- Output Assignment Process (Behavioral untuk latching output)
    OUTPUT_PROCESS: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                next_task_id_reg <= (others => '0');
                task_found_reg <= '0';
                valid_out_reg <= '0';
            elsif enable = '1' then
                if final_valid = '1' and final_priority >= 0 then
                    next_task_id_reg <= final_task_id;
                    task_found_reg <= '1';
                    valid_out_reg <= '1';
                else
                    next_task_id_reg <= (others => '0');
                    task_found_reg <= '0';
                    valid_out_reg <= '0';
                end if;
            else
                -- Hold previous values when not enabled
                next_task_id_reg <= next_task_id_reg;
                task_found_reg <= task_found_reg;
                valid_out_reg <= valid_out_reg;
            end if;
        end if;
    end process OUTPUT_PROCESS;
    
    -- Assign internal signals to outputs
    next_task_id <= next_task_id_reg;
    task_found <= task_found_reg;
    valid_out <= valid_out_reg;
    
end Dataflow;
