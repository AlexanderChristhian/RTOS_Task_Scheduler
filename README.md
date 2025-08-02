# Hardware Task Scheduler untuk Real-Time Operating System (RTOS)

**Nama:** Alexander Christhian  
**Kode Aslab:** AX  
**Proyek:** Implementasi Hardware Task Scheduler menggunakan VHDL

## Abstrak

### Latar Belakang
Sistem operasi real-time (RTOS) memerlukan mekanisme penjadwalan tugas yang efisien dan dapat diprediksi untuk memenuhi batasan waktu yang ketat. Implementasi penjadwal berbasis perangkat lunak seringkali mengalami keterbatasan dalam hal determinisme dan latensi. Oleh karena itu, diperlukan solusi berbasis perangkat keras yang dapat memberikan penjadwalan tugas dengan latensi rendah dan determinisme tinggi.

### Tujuan
Proyek ini bertujuan untuk merancang dan mengimplementasikan hardware task scheduler yang mampu melakukan operasi manajemen tugas dasar seperti pembuatan tugas (CREATE_TASK), pemblokiran tugas (BLOCK_TASK), pembukaan blokir tugas (UNBLOCK_TASK), dan penjadwalan tugas berikutnya (SCHEDULE_NEXT) dengan menggunakan algoritma prioritas. Scheduler ini dirancang untuk mendukung hingga 16 tugas dengan sistem prioritas 4-bit.

### Inspirasi
Proyek ini terinspirasi dari kebutuhan industri akan sistem embedded yang memiliki persyaratan real-time yang ketat, seperti sistem kontrol otomotif, sistem avionik, dan perangkat IoT kritis. Implementasi hardware scheduler dapat mengurangi overhead software dan meningkatkan predictability sistem secara keseluruhan.

## Metode

### Arsitektur Sistem
Hardware Task Scheduler dirancang menggunakan arsitektur yang terdiri dari empat komponen utama:

1. **Control Unit** - Unit kontrol berbasis finite state machine dengan microcode ROM
2. **Datapath** - Unit pemrosesan data dan routing sinyal
3. **TCB Memory** - Penyimpanan Task Control Block untuk semua tugas
4. **Scheduler Arbiter** - Unit arbitrasi untuk menentukan tugas dengan prioritas tertinggi

### Komponen Implementasi

#### 1. Control Unit (Modul Praktikum: Sequential Logic & State Machine)
Control Unit mengimplementasikan finite state machine dengan microcode ROM untuk mengontrol eksekusi perintah. Setiap perintah dipecah menjadi serangkaian microinstruction yang mengontrol sinyal-sinyal datapath.

**Fitur utama:**
- State machine dengan 4 state utama: IDLE, EXECUTE, WAIT, ERROR
- Microcode ROM dengan 16 alamat untuk berbagai operasi
- Branch logic untuk conditional execution
- Command decoder untuk mapping perintah ke alamat microcode

#### 2. Datapath (Modul Praktikum: Combinational Logic & Data Path Design)
Datapath menangani routing data dan operasi aritmatika/logika. Komponen ini menggunakan structural programming dengan instansiasi komponen dan dataflow style untuk multiplexer.

**Fitur utama:**
- Address multiplexer untuk pemilihan alamat TCB
- Data input multiplexer untuk operasi baca-modifikasi-tulis
- Pipeline register untuk stabilitas data selama operasi memori
- Counter dan register untuk manajemen alamat dan hasil

#### 3. TCB Memory (Modul Praktikum: Memory Design)
Implementasi memori dual-port yang menyimpan Task Control Block untuk setiap tugas. Setiap TCB berisi informasi task_id, prioritas, status validitas, dan state tugas.

**Fitur utama:**
- Memory 16 task dengan ukuran address 4-bit
- Interface baca/tulis synchronous
- Output array untuk akses paralel semua TCB oleh arbiter
- Register file implementation untuk performa tinggi

#### 4. Scheduler Arbiter (Modul Praktikum: Combinational Logic & Priority Encoder)
Implementasi tournament-style priority arbitration menggunakan comparison tree untuk menentukan tugas dengan prioritas tertinggi dalam waktu O(log n).

**Fitur utama:**
- Priority boosting algorithm (priority × 16 + task_index)
- 4-level comparison tree untuk 16 tugas
- Parallel comparison menggunakan for-generate statements
- Tie-breaking menggunakan task index

### Diagram Blok Sistem

![RTOS_Block_Diagram](https://hackmd.io/_uploads/B1CPOO5Pee.png)

Diagram di atas menunjukkan interconnection antara komponen-komponen utama dalam sistem. Control Unit bertindak sebagai pengontrol utama yang akan mengontrol semua operasi sebelum memasuki ke datapath. Datapath menangani alur data antara komponen-komponen lainnya yang berisikan Scheduler Arbiter untuk mengschedule task dan menentukan next task juga dengan TCB memory untuk menyimpan task yang telah di block.

### Struktur Data
```vhdl
type tcb_record is record
    task_id     : std_logic_vector(TASK_ID_WIDTH-1 downto 0);
    state       : task_state_type;  -- INVALID, READY, RUNNING, BLOCKED
    priority    : std_logic_vector(PRIORITY_WIDTH-1 downto 0);
    valid       : std_logic;
end record;
```

### Algoritma Penjadwalan
Sistem menggunakan algoritma priority-based scheduling dengan karakteristik:
- Preemptive priority scheduling
- Priority range: 0-15 (4-bit)
- Tie-breaking menggunakan task index (lower index akan terpilih)
- Priority boosting formula: boosted_priority = priority × 16 + task_index


## Dokumentasi

### Diagram Rangkaian Hasil Render

#### 1. Top-Level RTOS Scheduler
![RTOS-1](https://hackmd.io/_uploads/rkHCK_5vel.png)

Diagram menunjukkan top-level entity dengan interface input/output dan hubungan antar komponen utama.

#### 2. Control Unit
![Control_Unit-1](https://hackmd.io/_uploads/BJ90KdcPlg.png)

Control Unit menampilkan finite state machine dengan microcode ROM dan logic untuk branch conditions.

#### 3. Datapath
![Datapath-1](https://hackmd.io/_uploads/rJZJ5_cwel.png)

Datapath menunjukkan struktural programming dengan multiplexer, register, dan interconnection antar komponen.

#### 4. Scheduler Arbiter
![Scheduler_arbiter-1](https://hackmd.io/_uploads/SJckcdcPlx.png)

Arbiter menampilkan tournament-style comparison tree untuk menentukan tugas dengan prioritas tertinggi.

#### 5. TCB Memory
![TCB_memory-1](https://hackmd.io/_uploads/S1FlqO9Pee.png)


TCB Memory menunjukkan implementasi dual-port memory dengan register file untuk menyimpan Task Control Block.

### Skenario Pengujian dan Wave Diagram

#### Wave Diagram Komprehensif
![Waveform](https://hackmd.io/_uploads/rkWFiu9Dee.jpg)

Waveform di atas menunjukkan hasil simulasi lengkap dari hardware task scheduler yang mencakup 10 test case utama. Analisis waveform ini memperlihatkan timing behavior, signal propagation, dan validasi fungsionalitas sistem secara keseluruhan.

#### Interpretasi Signal Timing

**Clock dan Control Signals:**
- `clk`: Clock sistem dengan periode 10ns (100MHz)
- `reset`: Active high reset untuk inisialisasi sistem
- `enable`: Control signal untuk mengaktifkan operasi scheduler
- `busy`: Indikator status sistem sedang memproses perintah

**Command Interface:**
- `command`: 4-bit command input untuk operasi (CREATE_TASK=0001, BLOCK_TASK=0010, UNBLOCK_TASK=0011, SCHEDULE_NEXT=0100)
- `task_id_in`: Input task ID untuk operasi yang memerlukan target task
- `priority_in`: Input prioritas untuk operasi CREATE_TASK

**Data Flow Analysis:**
- `result`: Output task ID yang terpilih dari operasi SCHEDULE_NEXT
- `tcb_data_out`: Data yang dibaca dari TCB memory
- `tcb_address`: Address yang sedang diakses dalam TCB memory

#### Timeline Analisis Test Cases

**Test Case 1-2 (0-525ns): Task Creation Phase**
- Pembuatan Task 1 (Priority 5), Task 2 (Priority 10), Task 3 (Priority 3), Task 4 (Priority 8)
- Waveform menunjukkan setiap operasi CREATE_TASK membutuhkan sekitar 120ns untuk completion
- Signal `busy` aktif selama pemrosesan, menunjukkan sistem dalam state EXECUTE

**Test Case 3 (545-675ns): First Scheduling**
- Operasi SCHEDULE_NEXT pertama berhasil memilih Task 2 (result = 2)
- Priority arbitration berfungsi dengan benar, memilih task dengan prioritas tertinggi (10)
- Timing analysis menunjukkan operasi scheduling membutuhkan waktu ~130ns

**Test Case 4-5 (695-915ns): Task Blocking Scenario**
- Task 2 diblokir, mengubah state dari READY ke BLOCKED
- Scheduling berikutnya berhasil memilih Task 4 (result = 4) sebagai prioritas tertinggi yang tersedia
- Mendemonstrasikan bahwa blocked tasks tidak dipertimbangkan dalam arbitration

**Test Case 6-7 (935-1255ns): Critical Unblock Operation**
- Task 2 di-unblock, state berubah kembali ke READY
- **Critical Point**: Scheduling setelah unblock berhasil mengembalikan Task 2 (result = 2)
- Waveform memverifikasi bahwa prioritas Task 2 tetap preservation (priority = 10)
- Ini adalah test case yang sebelumnya mengalami failure, namun sekarang berhasil

**Test Case 8 (1275-2695ns): Stress Testing with Multiple Tasks**
- Pembuatan Task 5 hingga Task 16 untuk menguji kapasitas maksimal TCB
- Setiap task creation menunjukkan pattern timing yang konsisten
- Sistem menunjukkan stabilitas dalam menangani operasi berulang

**Test Case 9-10 (2715-3175ns): Full TCB and Priority Management**
- Scheduling dengan TCB penuh berhasil memilih Task 15
- Multiple blocking operations (Task 15, Task 14) diikuti scheduling
- Final scheduling memilih Task 13, menunjukkan algoritma arbitration berfungsi dengan benar

#### Signal Integrity Analysis

**Memory Timing Verification:**
- `tcb_read_enable` dan `tcb_write_enable` menunjukkan proper setup/hold timing
- `tcb_address` stabil selama operasi memory access
- Pipeline register implementation berhasil mengatasi race condition yang sebelumnya terjadi

**Data Coherency:**
- Tidak ada signal 'U' (undefined) yang terdeteksi dalam waveform final
- Task ID dan priority values tetap konsisten selama operasi BLOCK/UNBLOCK
- Debug signals menunjukkan internal state transitions yang valid

**Performance Metrics:**
- Average operation completion time: ~120-130ns
- Maximum system latency: <150ns untuk operasi paling kompleks
- Clock efficiency: Sistem memanfaatkan setiap clock cycle secara optimal

#### Validation Results

Berdasarkan analisis waveform, semua test case berhasil dengan hasil kesimpulan:

**Task Creation**: Semua 16 task berhasil dibuat dengan prioritas yang tepat 
**Priority-Based Scheduling**: Arbiter selalu memilih task dengan prioritas tertinggi 
**Task Blocking/Unblocking**: State transitions berfungsi tanpa korupsi data 
**Priority Preservation**: Prioritas task tetap utuh setelah operasi UNBLOCK 
**Memory Integrity**: Tidak ada race condition atau data corruption  
**System Stability**: Konsisten dalam menangani operasi berulang dan edge cases

## Masalah Implementasi

### 1. Race Condition dalam Process Sensitivity
**Masalah:** Process TCB_DATA_INPUT_MUX awalnya sensitif terhadap priority_in, menyebabkan re-evaluasi yang tidak diinginkan selama operasi UNBLOCK ketika priority_in berubah menjadi "0000".

**Solusi:** Memodifikasi process agar tidak sensitif terhadap priority_in dan memastikan bahwa operasi UNBLOCK sepenuhnya mengabaikan input priority_in.

```vhdl
-- Sebelum: Process sensitif terhadap priority_in
TCB_DATA_INPUT_MUX: process(operation_sel, task_id_in, priority_in, ...)

-- Sesudah: Process tidak menggunakan priority_in untuk UNBLOCK
when CMD_UNBLOCK_TASK =>
    if tcb_write_enable = '1' then
        temp_tcb := tcb_read_data_latch;  -- Gunakan data yang di-latch
        temp_tcb.state := TASK_READY;     -- Hanya ubah state
    end if;
```

### 2. Korupsi Output Selama Operasi Memory Write
**Masalah:** Signal tcb_write_enable menyebabkan update result latch yang tidak diinginkan selama operasi BLOCK/UNBLOCK, mengkorupsi output scheduler.

**Solusi:** Menghilangkan kondisi tcb_write_enable dari RESULT_LATCH_PROCESS dan memastikan bahwa result hanya di-latch selama operasi SCHEDULE.

```vhdl
-- Sebelum: Result latch tergantung pada tcb_write_enable
elsif result_latch_enable = '1' and tcb_write_enable = '1' then

-- Sesudah: Result latch hanya bergantung pada result_latch_enable
elsif result_latch_enable = '1' then
```

### 3. Race Condition Read-During-Write pada Memory
**Masalah:** Selama operasi BLOCK/UNBLOCK, data tcb_data_out menjadi tidak stabil atau undefined ('U') ketika memory dalam mode write, menyebabkan korupsi task_id dan prioritas.

**Solusi:** Implementasi pipeline register untuk men-latch data pada cycle read terpisah dan menggunakan data yang di-latch selama cycle write.

```vhdl
-- Pipeline register untuk stabilitas data
PIPELINE_READ_REGISTER: process(clk)
    variable read_enable_delayed : std_logic := '0';
begin
    if rising_edge(clk) then
        if read_enable_delayed = '1' then
            tcb_read_data_latch <= tcb_data_out;  -- Latch satu cycle kemudian
        end if;
        read_enable_delayed := tcb_read_enable;
    end if;
end process;
```

### 4. Timing Issues dalam Memory Interface
**Masalah:** TCB memory membutuhkan waktu setup dan hold yang cukup untuk menghasilkan output yang valid, tetapi latch process mencoba mengambil data terlalu cepat.

**Solusi:** Menggunakan two-stage pipeline approach dimana data di-latch satu clock cycle setelah read enable aktif, memberikan waktu yang cukup bagi memory untuk menghasilkan output yang stabil.

### 5. Kompleksitas Debugging Microcode Execution
**Masalah:** Sulit untuk men-debug eksekusi microcode dan memahami state internal sistem selama operasi kompleks.

**Solusi:** Menambahkan comprehensive debug infrastructure dengan exposure internal signals untuk waveform monitoring, termasuk debug port untuk TCB array, read data latch, dan operation tracking.

```vhdl
-- Debug ports yang ditambahkan
debug_tcb_array     : out tcb_array_type;
debug_read_latch    : out tcb_record;
debug_operation_phase : signal string(1 to 10);
```

### Metodologi Debugging
1. **Incremental Testing:** Memulai dengan test case sederhana dan bertahap menambah kompleksitas
2. **Signal Tracing:** Menggunakan waveform viewer untuk melacak propagasi sinyal
3. **Assertion-Based Verification:** Menambahkan assert statements dalam testbench untuk automatic checking
4. **Debug Signal Infrastructure:** Menambahkan port debug untuk visibilitas internal state

Melalui proses debugging yang sistematis ini, berhasil mengidentifikasi dan menyelesaikan masalah-masalah critical yang mempengaruhi fungsionalitas dasar scheduler, sehingga sistem dapat beroperasi sesuai dengan spesifikasi yang diharapkan.
