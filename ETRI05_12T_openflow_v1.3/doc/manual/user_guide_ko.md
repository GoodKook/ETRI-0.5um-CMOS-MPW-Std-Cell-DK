# ETRI 0.5 µm 12트랙 표준셀 오픈소스 툴 사용 안내서

ETRI05_12T_openflow v1.3 · 2026-12-06

이 안내서는 8 × 8 곱셈기라는 설계 하나를 Verilog에서 시작해 배치·배선과 검증을 마친 레이아웃까지
진행합니다. 쓰는 툴은 이 패키지가 지원하는 오픈소스 툴입니다. 단계마다 툴이 무엇을 읽고 무엇을 쓰는지,
결과 파일을 어떻게 읽는지, 레이아웃이 어떻게 생겼는지를 함께 설명합니다. 안내서의 명령은 모두 이 안내서를
만들 때 패키지에서 실제로 실행한 것이고, 수치, 발췌, 그림도 모두 그 실행 결과입니다.

장 순서대로 본 흐름은 다음과 같습니다.

- **RTL 시뮬레이션** (Yosys): Verilog가 원하는 대로 동작하는가?
- **합성** (Yosys): Verilog를 ETRI 표준셀로 바꾸기
- **게이트 수준 시뮬레이션** (Yosys): 셀 넷리스트도 똑같이 동작하는가?
- **정적 타이밍 분석** (OpenSTA): 배치 전과 후, 여러 코너에서 충분히 빠른가?
- **배치·배선** (OpenROAD): 셀을 행에 놓고, 클록 트리를 만들고, 배선을 그리기
- **DRC** (magic): 그리기 규칙을 지켰는가?
- **LVS** (netgen): 레이아웃이 넷리스트와 정확히 같은 회로인가?
- **셀 시뮬레이션** (ngspice): 셀 하나가 트랜지스터 수준에서 어떻게 동작하는가?
- **레이아웃 보기** (KLayout, magic): 셀과 블록 살펴보기

파일은 모두 `examples/mult8/`에 있고, 그 안의 `run.sh`가 전체 흐름을 실행합니다.

## 1. 시작하기 전에

### 1.1 툴

| 툴 | 용도 | 확인한 버전 |
|---|---|---|
| Yosys | RTL·게이트 수준 시뮬레이션, 합성 | Yosys 0.71+140 |
| OpenSTA (`sta`) | 정적 타이밍 분석 | OpenSTA 3.2.0 |
| ngspice | 트랜지스터 수준 시뮬레이션 | ngspice 47 |
| magic 8.3 | 레이아웃 보기·편집, DRC, 추출 | magic 8.3.704 |
| netgen 1.5 | LVS(넷리스트 비교) | netgen 1.5 |
| KLayout (프로그램과 Python 모듈, `pip install klayout`) | 레이아웃 보기, 그림 만들기 | KLayout 0.30.14 |
| Python 3 | 보조 스크립트 | Python 3.9 이상 |
| OpenROAD | 평면 배치, 셀 배치, 클록 트리, 배선 (8장) | OpenROAD build ? |

툴은 `PATH`에서 찾습니다. 다른 위치에 설치한 툴을 쓰려면 `run.sh`를 실행하기 전에 `YOSYS`, `STA`, `NGSPICE`,
`MAGIC`, `NETGEN`, `OPENROAD`, `PYTHON`에 경로를 지정하세요.

OpenROAD는 리눅스 배포판 패키지로 제공되는 경우가 드뭅니다. `litex-hub` conda 채널에 미리 빌드된 실행 파일이
있어 관리자 권한 없이 내 폴더에 설치할 수 있습니다.

```bash
conda create -y -p ~/tools/openroad-env -c litex-hub -c conda-forge openroad
export OPENROAD=~/tools/openroad-env/bin/openroad
```

OpenROAD가 없으면 `run.sh`는 배치·배선 단계를 건너뛰고 패키지에 들어 있는 배선 결과(`mult8.def`,
`mult8.gds` 등)를 씁니다. 그래서 뒤의 장은 모두 그대로 따라 할 수 있습니다.

### 1.2 압축을 풀고 한 번에 실행하기

```bash
unzip ETRI05_12T_openflow_v1.3.zip
cd ETRI05_12T_openflow_v1.3/examples/mult8
./run.sh
```

`run.sh`는 단계마다 한 줄씩 결과를 출력합니다. 전체 출력은 부록 B에 있습니다. 아래 각 장에서는 단계를 하나씩
직접 실행해서 파일을 보고 고쳐 볼 수 있게 합니다.

### 1.3 패키지 구성

| 폴더 | 내용 |
|---|---|
| `lib/` | Liberty 타이밍 모델: ETRI TT 원본과 25개 PVT 코너 |
| `lef/` | 셀 38개와 배선층의 추상 레이아웃(크기, 핀, 장애물) |
| `gds/` | 셀의 전체 마스크 레이아웃과 GDS 층 대응표 |
| `verilog/` | 셀 기능 모델 |
| `spice/` | ngspice 넷리스트(회로도, ETRI 추출), 코너 모델, 셀별 테스트벤치 |
| `magic/`, `netgen/` | magic 공정 파일과 셀, netgen LVS 설정 |
| `klayout/` | `etri05.lyp`: KLayout 층 이름과 색 |
| `def/`, `openroad/` | 두 번째 배치·배선 예제(DEF), OpenROAD용 배선 RC 설정 |
| `examples/` | 이 안내서의 곱셈기(`mult8/`)와 코너 일괄 분석이 있는 시프트 레지스터(`shift_reg_8bit/`) |
| `doc/` | 이 안내서, 데이터북, 셀별 데이터시트 |

### 1.4 알아 둘 개념 다섯 가지

**표준셀과 행(row).** 논리 게이트마다 높이가 같은 레이아웃이 미리 그려져 있습니다. 셀은 행 안에 나란히
놓이고, 각 셀 위쪽(VDD)과 아래쪽(VSS)의 전원 레일이 이어져 하나의 선이 됩니다. 행은 한 줄씩 뒤집어 놓아
이웃한 행이 레일을 같이 씁니다.

**Liberty와 PVT 코너.** Liberty 파일에는 셀마다 논리 기능, 입력 핀 용량, 그리고 입력 전이 시간과 출력
부하에 따른 지연 표가 들어 있습니다. 이 값은 공정(P: 느린·보통·빠른 트랜지스터), 전원 전압(V), 온도(T)에
따라 달라집니다. 이 조합 하나하나를 *코너*라고 부르며, 패키지에는 ETRI TT 코너와 25개 코너가 더 있습니다.

**setup, hold, slack.** 플립플롭은 데이터 입력이 클록 에지보다 조금 앞서(*setup*), 그리고 클록 에지 뒤로도
조금 더(*hold*) 안정되어 있어야 합니다. *slack*은 그 여유로, 양수면 조건을 만족한다는 뜻입니다. setup은
가장 느린 코너에서, hold는 가장 빠른 코너에서 확인합니다.

**기생 성분.** 레이아웃을 그리면 배선마다 저항과 용량이 생깁니다. 이를 SPEF 파일로 쓰고, 타이밍 툴이 읽어
지연을 다시 계산합니다.

**DRC와 LVS.** DRC(설계 규칙 검사)는 도형이 공정 규칙(폭, 간격, 감쌈)을 지키는지 봅니다. LVS(레이아웃 대
회로도)는 레이아웃에서 트랜지스터와 연결을 뽑아 넷리스트와 비교합니다.

## 2. 라이브러리 한눈에 보기

### 2.1 셀 레이아웃

![NAND2X1: 셀 경계, 행 높이, 전원 레일, 핀](figures/cell_annotated.png)

그림은 패키지 GDS의 NAND2X1을 KLayout 층 파일로 그린 것입니다. 분홍색 사각형은 LEF에 적힌 셀 경계
(*맞붙임 상자*)로, 높이는 모든 셀이 36 µm이고 폭은 사이트 3.2 µm의 배수입니다. PMOS 트랜지스터는 위쪽
n-well 안에, NMOS는 아래쪽에 있습니다. 세로로 지나가는 붉은 선 두 개가 게이트(POLY1)입니다. 입력 A, B와
출력 Y는 셀 가운데의 MET1 핀이고, 배선기는 MET2에서 VIA1을 거쳐 이 핀에 닿습니다.

### 2.2 층

| 층 | GDS 층/데이터형 | 용도 |
|---|---|---|
| NWELL | 2/0 | n-well (PMOS의 몸체) |
| ACT | 11/0 | 활성 영역 (소스, 드레인, 채널) |
| POLY1 | 12/0 | 게이트 폴리실리콘 |
| NSD / PSD | 14/0 / 15/0 | n+ / p+ 주입 |
| CONT | 31/0 | 활성 영역이나 폴리에서 MET1로 가는 콘택 |
| MET1 | 32/0 | 금속 1: 셀 내부 배선, 핀, 전원 레일 |
| VIA1 | 33/0 | MET1–MET2 비아 |
| MET2 | 34/0 | 금속 2: 세로 배선 |
| VIA2 | 35/0 | MET2–MET3 비아 |
| MET3 | 36/0 | 금속 3: 가로 배선 |
| MET1TXT / MET2TXT / MET3TXT | 42/0 / 44/0 / 46/0 | 핀·넷 이름표 |

어떤 GDS든 이 이름과 색으로 열려면 `klayout -l ../../klayout/etri05.lyp <파일.gds>`로 엽니다.

### 2.3 셀의 LEF 보기

배치·배선 툴은 트랜지스터가 아니라 셀 경계, 핀, 장애물만 있으면 됩니다. 그것이 LEF입니다.

```text
MACRO NAND2X1
  CLASS CORE ;
  ORIGIN 0 0 ;
  FOREIGN NAND2X1 0 0 ;
  SIZE 9.6 BY 36 ;
  SYMMETRY X Y ;
  SITE core ;
  PIN A
    DIRECTION INPUT ;
    USE SIGNAL ;
    PORT
      LAYER MET1 ;
        RECT 0.6 15.5 2.6 18.7 ;
    END
  END A
  PIN B
    DIRECTION INPUT ;
    USE SIGNAL ;
    PORT
      LAYER MET1 ;
        RECT 7 15.5 9 18.7 ;
    END
  END B
  PIN VDD
```

`SIZE 9.6 BY 36`은 셀 경계(µm), `SITE core`는 배치 격자, `SYMMETRY X Y`는 뒤집어 놓을 수 있다는 뜻입니다.
`PIN`마다 방향과, 지정한 층에서 배선기가 연결할 수 있는 사각형(`RECT x1 y1 x2 y2`, µm)이 적혀 있습니다.

### 2.4 셀의 Liberty 보기

타이밍 툴은 Liberty를 읽습니다. 아래는 ETRI TT 파일에서 INVX1 출력의 상승 지연 표입니다.

```text
cell_rise(tmg_ntin_oload_5x5) {
          index_1("0.15, 0.35, 0.7, 1.3, 2.2");
          index_2("0.0034, 0.0133, 0.0522, 0.2043, 1.2");
          values("0.226, 0.2426, 0.3069, 0.5601, 2.218",\
                 "0.2968, 0.3149, 0.3822, 0.6313, 2.284",\
                 "0.3911, 0.4129, 0.4931, 0.7645, 2.405",\
                 "0.5163, 0.5436, 0.6414, 0.9617, 2.618",\
                 "0.6644, 0.6979, 0.8175, 1.199, 2.957");
        }
```

`index_1`은 입력 전이 시간(ns), `index_2`는 출력 부하(pF)입니다. `values`는 입력 전이마다 한 줄, 부하마다 한
칸씩 지연(ns)을 담고 있고, 툴은 이 점들 사이를 보간합니다. 하강 지연과 출력 전이 시간에도 같은 표가
있습니다. 아래 그림은 이 표의 가운데 줄을, 같은 표의 느린 코너와 빠른 코너 값과 함께 그린 것입니다.

![코너 세 개에서 INVX1의 부하에 따른 지연](figures/delay_corners.png)

### 2.5 코너 고르기

25개 코너 파일의 이름은 `…_std_<공정>_<전압>v_<온도>c.lib` 형식입니다. 공정은 tt, ss, ff, sf, fs, 전압은
4p50, 5p00, 5p50, 온도는 m40, 27, 85입니다. 빠르게 확인할 때는 세 개면 됩니다.

| 목적 | 코너 | 이유 |
|---|---|---|
| 기준 | `tt` (ETRI 원본, 5.0 V, 25 °C) | 보통 실리콘 |
| setup (충분히 빠른가?) | `ss_4p50v_85c` | 느린 트랜지스터, 낮은 전압, 고온 |
| hold (너무 빠른 곳은 없는가?) | `ff_5p50v_m40c` | 빠른 트랜지스터, 높은 전압, 저온 |

## 3. 예제 설계

`mult8.v`는 8비트 수 두 개를 곱합니다. 입력과 출력에 레지스터가 있어서, `a`와 `b`가 클록 에지에서 저장되고
곱 `p`는 다음 에지에서 나옵니다. 입력 레지스터와 출력 레지스터 사이는 순수 논리 회로이고, 우리가 속도를 잴
경로가 바로 여기입니다.

```verilog
// 8 x 8 unsigned multiplier with registered inputs and output
// a, b are captured on a rising clock edge; p = a * b appears one clock later.
module mult8 (input clk, input rst_n, input [7:0] a, input [7:0] b, output reg [15:0] p);
  reg [7:0] ra, rb;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      ra <= 8'd0; rb <= 8'd0; p <= 16'd0;
    end else begin
      ra <= a; rb <= b;
      p  <= ra * rb;
    end
endmodule
```

`tb_mult8.v`가 입력을 넣고 결과를 검사합니다. Yosys는 합성 가능한 코드만 시뮬레이션하므로 테스트도 작은
회로로 만들었습니다. 16비트 LFSR이 매 클록 새 의사 난수 `a`, `b`를 만들고, 설계와 같은 만큼 늦춘 정답 곱과
`p`를 비교해 다를 때마다 `err`를 하나씩 올립니다. `ok`는 첫 결과가 나온 뒤 오류가 없는 동안 1입니다.

```verilog
// Self-checking stimulus for Yosys "sim": a 16-bit LFSR drives a and b; a reference product,
// delayed like the design, is compared with p every cycle. err counts mismatches.
module tb_mult8 (input clk, input rst_n, output [7:0] a, output [7:0] b, output [15:0] p,
                 output [15:0] expect, output ok, output [7:0] err);
  reg [15:0] lfsr;
  reg [15:0] e1, e2;
  reg [1:0] valid;
  reg [7:0] nerr;
  wire fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
  assign a = lfsr[7:0];
  assign b = lfsr[15:8];
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      lfsr <= 16'hACE1; e1 <= 16'd0; e2 <= 16'd0; valid <= 2'd0; nerr <= 8'd0;
    end else begin
      lfsr <= {lfsr[14:0], fb};
      e1 <= a * b;
      e2 <= e1;
      valid <= {valid[0], 1'b1};
      if (valid[1] && p != e2) nerr <= nerr + 8'd1;
    end
  assign expect = e2;
  assign ok = valid[1] && (nerr == 8'd0);
  assign err = nerr;
  mult8 dut (.clk(clk), .rst_n(rst_n), .a(a), .b(b), .p(p));
endmodule
```

## 4. RTL 시뮬레이션 (Yosys)

```bash
yosys -q -p "read_verilog mult8.v tb_mult8.v; prep -top tb_mult8; sim -clock clk -resetn rst_n -n 40 -vcd rtl.vcd"
```

`prep`이 설계를 구성하고, `sim`이 `clk`를 토글하며 첫 클록 동안 `rst_n`을 0으로 둔 채 40클록을 돌리고 모든
신호를 `rtl.vcd`에 씁니다(GTKWave 같은 VCD 뷰어로 열 수 있습니다). 처음 몇 클록은 다음과 같습니다.

![RTL 시뮬레이션: a, b가 클록마다 바뀌고 p가 두 에지 뒤에 따라오며 err는 0](figures/rtl_waveform.png)

왼쪽부터 읽으면, 리셋이 풀린 뒤 `a` = 225, `b` = 172이고, 두 클록 에지 뒤 `p` = 38700 = 225 × 172입니다.
첫 곱이 나오면 `ok`가 1이 되고 `err`는 계속 0입니다. RTL이 올바릅니다.

## 5. 합성 (Yosys)

`synth.tcl`이 Verilog를 ETRI 셀 넷리스트로 바꿉니다.

```tcl
# Yosys: map mult8 onto the ETRI 12T cells (LIB = Liberty file)
yosys -import
set LIB $::env(LIB)
read_verilog mult8.v
synth -top mult8 -flatten
dfflibmap -liberty $LIB
abc -liberty $LIB -D 50000
opt_clean
hilomap -singleton -hicell TIEHIX1 Y -locell TIELOX1 Y
setundef -zero
splitnets
opt_clean -purge
stat -liberty $LIB
write_verilog -noattr -noexpr mult8.yosys.v
```

한 줄씩 보면 다음과 같습니다.
- `synth`: 논리를 일반적으로 최적화합니다(`*`가 덧셈기로 바뀜).
- `dfflibmap`: 플립플롭을 라이브러리 플립플롭으로 바꿉니다.
- `abc`: 셀 타이밍을 보며 논리를 라이브러리 게이트로 맞춥니다(`-D`는 목표 지연, ps).
- `hilomap -singleton`: 상수 1을 TIEHIX1 하나로 만듭니다.
- `splitnets`, `opt_clean -purge`: 어떤 툴이든 읽을 수 있는 깔끔한 넷리스트로 정리합니다.
- `stat`: 셀 수와 면적을 출력합니다.

```bash
LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib yosys -c synth.tcl > synth.log
```

결과는 셀 348개, 셀 면적 220377.6 µm²(0.220 mm²)입니다.

| 셀 | 개수 | 면적 (µm²) |
|---|---|---|
| AND2X1 | 4 | 1843.2 |
| AOI21X1 | 15 | 6912.0 |
| AOI22X1 | 6 | 3456.0 |
| DFFSRX1 | 32 | 70041.6 |
| INVX1 | 29 | 6681.6 |
| MUX2X1 | 1 | 576.0 |
| NAND2X1 | 80 | 27648.0 |
| NAND3X1 | 20 | 9216.0 |
| NOR2X1 | 28 | 9676.8 |
| NOR3X1 | 2 | 921.6 |
| OAI21X1 | 25 | 11520.0 |
| OAI22X1 | 4 | 2304.0 |
| OR2X1 | 2 | 921.6 |
| TIEHIX1 | 1 | 230.4 |
| XNOR2X1 | 63 | 43545.6 |
| XOR2X1 | 36 | 24883.2 |

레지스터에 비동기 리셋이 있어서 플립플롭 32개가 DFFSRX1로 들어갔고, 쓰지 않는 set 입력은 TIEHIX1 하나로
1에 묶였습니다. XOR/XNOR 게이트는 덧셈기의 합 비트, NAND/NOR/AOI/OAI 게이트는 자리올림과 부분곱입니다.
넷리스트는 `mult8.yosys.v`에 저장됩니다.

## 6. 게이트 수준 시뮬레이션 (Yosys)

```text
# Yosys: simulate the synthesized gate netlist; cell behaviour comes from the Liberty functions
read_liberty -ignore_miss_func ../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib
read_verilog mult8.yosys.v tb_mult8.v
hierarchy -top tb_mult8
proc
flatten
sim -clock clk -resetn rst_n -n 40 -vcd gate.vcd
```

```bash
yosys -q -s gate_sim.ys
python3 vcd_compare.py rtl.vcd gate.vcd p ok err
```

`read_liberty`가 Liberty 파일에 있는 셀마다의 논리 기능을 시뮬레이션 모델로 바꿔 주므로, 같은 자극으로
넷리스트를 돌릴 수 있습니다. `vcd_compare.py`는 두 파형을 클록 상승 에지마다 비교합니다. 결과: 에지
40개, `identical`.

## 7. 배치 전 정적 타이밍 분석 (OpenSTA)

### 7.1 제약 조건

`mult8.sdc`는 타이밍 툴에 "충분히 빠르다"의 기준을 알려 줍니다.

```tcl
# 50 ns clock (20 MHz); inputs arrive 5 ns after the clock, outputs are needed 5 ns before the next one
create_clock -name clk -period 50 [get_ports clk]
set_input_delay  5 -clock clk [get_ports {a[*] b[*] rst_n}]
set_output_delay 5 -clock clk [get_ports {p[*]}]
set_input_transition 0.5 [all_inputs]
set_load 0.05 [all_outputs]
```

클록은 50 ns(20 MHz)입니다. 입력은 클록 에지 5 ns 뒤에 도착하고, 출력은 다음 에지 5 ns 전에
준비되어야 합니다. 입력 전이 시간은 0.5 ns, 출력마다 부하는 0.05 pF입니다.

### 7.2 타이밍 스크립트

```tcl
# OpenSTA: one Liberty corner (LIB), a netlist (NETLIST) and, after layout, wire parasitics (SPEF)
read_liberty $::env(LIB)
read_verilog $::env(NETLIST)
link_design mult8
read_sdc mult8.sdc
# after layout: wire parasitics, and the clock arrives through the clock tree (propagated, not ideal)
if {[info exists ::env(SPEF)] && $::env(SPEF) ne ""} {
  read_spef $::env(SPEF)
  set_propagated_clock [all_clocks]
}
# 1) the critical flip-flop-to-flip-flop path (the multiplier itself)
report_checks -path_delay max -from [all_registers -clock_pins] -to [all_registers -data_pins] -fields {slew cap fanout} -digits 3
# 2) worst path of every path group (incl. inputs, outputs and the asynchronous reset), setup and hold
report_checks -path_delay max -digits 3
report_checks -path_delay min -digits 3
puts "worst setup slack [format %.3f [worst_slack -max]]"
puts "worst hold slack [format %.3f [worst_slack -min]]"
foreach {kind dly} {setup max hold min} {
  set p [find_timing_paths -from [all_registers -clock_pins] -to [all_registers -data_pins] -path_delay $dly]
  puts "reg-to-reg $kind slack [format %.3f [get_property [lindex $p 0] slack]]"
}
```

Liberty 코너 하나(`LIB`), 넷리스트(`NETLIST`), 제약 조건을 읽고, 배치 후에는 배선 기생 성분(`SPEF`)도
읽습니다. 먼저 플립플롭 사이의 임계 경로를, 이어서 경로 그룹마다 최악 경로를 보고하고, 최악 slack을
출력합니다.

```bash
for c in tt ss_4p50v_85c ff_5p50v_m40c; do
  LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_$c.lib NETLIST=mult8.yosys.v SPEF= \
    sta -no_splash -exit sta.tcl > sta_pre_$c.rpt
done
```

| 코너 | 플립플롭 setup slack (ns) | 플립플롭 hold slack (ns) | 최악 setup (ns) | 최악 hold (ns) |
|---|---|---|---|---|
| TT 5.0 V 25 °C (ETRI) | 23.680 | 2.856 | 23.680 | 2.856 |
| SS 4.5 V 85 °C | 14.595 | 3.820 | 14.595 | 2.999 |
| FF 5.5 V −40 °C | 30.245 | 2.161 | 30.245 | 2.161 |

세 코너 모두 slack이 양수입니다. 4.5 V, 85 °C의 느린 실리콘에서도 곱셈기가 20 MHz로 동작합니다.
아직은 배선을 이상적으로 보며, 11장에서 배선을 넣습니다.

## 8. 배치·배선 (OpenROAD)

### 8.1 이 단계가 하는 일

```bash
$OPENROAD -no_init -exit pnr.tcl > pnr.log
G=../../gds/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
cp mult8.def mult8_route.def
python3 fix_via_stack.py mult8_route.def mult8.def ../../openroad/etri05_tech_openroad.lef \
  ../../openroad/etri05_std_openroad.lef $G.gds $G.layermap mult8
python3 def2gds.py mult8.def ../../openroad/etri05_tech_openroad.lef ../../openroad/etri05_std_openroad.lef \
  $G.gds $G.layermap mult8 mult8.gds
for c in typical best worst; do
  python3 def2spef.py mult8.def ../../openroad/etri05_std_openroad.lef ../../openroad/etri05_rc_$c.tcl mult8_$c.spef
done
```

`pnr.tcl`은 합성한 넷리스트 `mult8.yosys.v`를 읽고, `fix_via_stack.py`가 그 DEF를 수리하며(8.5), 나머지 보조
스크립트 두 개가 DEF를 GDS와 SPEF로 바꿉니다.
만들어지는 파일은 다음과 같습니다.

| 파일 | 만드는 것 | 내용 |
|---|---|---|
| `mult8.def` | `pnr.tcl`, `fix_via_stack.py` | 배치·배선을 마친 블록: 다이, 행, 셀 위치, 배선과 비아 전부 (8.5의 수리 후) |
| `mult8_route.def` | `pnr.tcl` | 배선기가 쓴 그대로의 블록 (수리 전) |
| `mult8_pnr.v` | `pnr.tcl` | P&R 후 넷리스트: 합성한 셀, 클록 트리·hold 버퍼, 필러 |
| `route_drc.rpt` | `pnr.tcl` | 상세 배선기가 남긴 규칙 위반 (없으면 빈 파일) |
| `pnr.log` | `pnr.tcl` | OpenROAD 로그. 마지막에 세 코너의 슬랙과 배선 위반 수가 나옴 |
| `mult8.gds` | `def2gds.py` | 전체 마스크 레이아웃: 패키지 GDS의 셀 레이아웃, 배선, 비아, 핀 이름 |
| `mult8_typical.spef`, `mult8_best.spef`, `mult8_worst.spef` | `def2spef.py` | 세 RC 코너에서 넷마다의 배선 R과 C (11장) |

OpenROAD는 GDS를 직접 쓰지 않습니다. `def2gds.py`(KLayout Python 모듈)가 배치된 자리마다 패키지 GDS의 셀
레이아웃을 넣고, 배선과 비아를 층 대응표의 층 번호로, 핀 이름을 텍스트 층에, VDD/VSS 이름을 전원 링에
더합니다. `def2spef.py`는 배선 조각마다 RC 파일의 µm당 값으로 저항과 커패시턴스를, 비아마다 저항을 만듭니다.

데스크톱 PC에서 이 단계 전체는 몇 분 걸리고, 대부분은 상세 배선 시간입니다.

### 8.2 스크립트를 단계별로 보기

```tcl
# OpenROAD: floorplan, power grid, placement, clock tree, routing for mult8 (run: openroad -no_init -exit pnr.tcl)
set P ../..
set L $P/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
set_thread_count 4

# read: OpenROAD copies of the LEFs (see the guide, 8.3), three timing corners, netlist, constraints, wire RC
read_lef $P/openroad/etri05_tech_openroad.lef
read_lef $P/openroad/etri05_std_openroad.lef
# timing corners: OpenROAD up to 26Q2 uses define_corners + read_liberty -corner; newer OpenROAD (OpenSTA scenes)
# reads the libraries first and names each corner with define_scene. The corner names are the same in both.
set libs [list tt ${L}_tt.lib ss ${L}_ss_4p50v_85c.lib ff ${L}_ff_5p50v_m40c.lib]
if {[info commands define_corners] ne ""} {
  define_corners {*}[dict keys $libs]
  dict for {c f} $libs { read_liberty -corner $c $f }
} else {
  dict for {c f} $libs { read_liberty $f }
  dict for {c f} $libs { define_scene $c -liberty $f }
}
read_verilog mult8.yosys.v
link_design mult8
read_sdc mult8.sdc
source $P/openroad/etri05_rc_corners.tcl

# floorplan: rows of the 'core' site, routing tracks, I/O pins on the boundary
initialize_floorplan -utilization 55 -aspect_ratio 1.0 -core_space 24 -site core
make_tracks
place_pins -hor_layers MET3 -ver_layers MET2

# power: MET1 rails on the cell rows, a MET2/MET3 ring, horizontal MET3 straps across the ring
add_global_connection -net VDD -pin_pattern {^VDD$} -power
add_global_connection -net VSS -pin_pattern {^VSS$} -ground
set_voltage_domain -name CORE -power VDD -ground VSS
define_pdn_grid -name core -voltage_domains CORE
add_pdn_ring -grid core -layers {MET3 MET2} -widths {6 6} -spacings {3 3} -core_offsets {4 4}
add_pdn_stripe -grid core -layer MET1 -width 2 -followpins -extend_to_core_ring
add_pdn_stripe -grid core -layer MET3 -width 6 -pitch 120 -offset 60 -extend_to_core_ring
add_pdn_connect -grid core -layers {MET1 MET2}
add_pdn_connect -grid core -layers {MET2 MET3}
pdngen

# placement and electrical repair (slew, load, fanout)
global_placement -density 0.6
estimate_parasitics -placement
repair_design
detailed_placement

# clock tree, then hold repair at all three corners. Newer OpenROAD takes the range of its buffer
# characterization from Liberty max_transition only (else error CTS-0107); the ETRI Liberty has none, so pass
# the largest input transition and the max_capacitance of the root buffer from the TT Liberty (in s and F)
if {[info commands configure_cts_characterization] ne ""} {
  set f [open ${L}_tt.lib]; set t [read $f]; close $f
  regexp -indices {cell\s*\(\s*"?CLKBUFX4"?\s*\)} $t b
  set c [string range $t [lindex $b 1] [string first "\n  cell(" $t [lindex $b 1]]]
  set s 0; set cap 0
  foreach {- i} [regexp -all -inline {index_1\s*\(\s*"([^"]*)"} $c] { foreach v [split $i ,] { set s [expr {max($s, $v)}] } }
  foreach {- v} [regexp -all -inline {max_capacitance\s*:\s*([\d.eE+-]+)} $c] { set cap [expr {max($cap, $v)}] }
  configure_cts_characterization -max_slew [expr {$s * 1e-9}] -max_cap [expr {$cap * 1e-12}]
}
clock_tree_synthesis -root_buf CLKBUFX4 -buf_list {CLKBUFX1 CLKBUFX2 CLKBUFX4}
set_propagated_clock [all_clocks]
estimate_parasitics -placement
repair_timing -hold
detailed_placement
filler_placement {FILLX4 FILLX3 FILLX2 FILLX1}
check_placement

# routing on MET2 (vertical) and MET3 (horizontal); MET1 stays inside the cells
set_routing_layers -signal MET2-MET3 -clock MET2-MET3
global_route
# Newer OpenROAD (e.g. 26Q2) takes the detailed-routing range from set_routing_layers and rejects the two layer options
# of detailed_route (DRT-0509); older builds ignore set_routing_layers there and would also route on MET1, so they
# get the options. The report path is set once for the router and the count below.
set drt_layers {-bottom_routing_layer MET2 -top_routing_layer MET3}
if {[catch {info body detailed_route} b] || [string match {*deprecated*set_routing_layers*} $b]} { set drt_layers {} }
set route_drc_report route_drc.rpt
file mkdir [file dirname $route_drc_report]
detailed_route -output_drc $route_drc_report -verbose 1 {*}$drt_layers

# results
estimate_parasitics -global_routing
set k [expr {[info commands define_corners] ne "" ? "-corner" : "-scene"}]
foreach c {tt ss ff} {
  puts "corner $c: worst setup slack [format %.3f [worst_slack -max $k $c]], worst hold slack [format %.3f [worst_slack -min $k $c]]"
}
set n 0
if {[file exists $route_drc_report]} {
  set f [open $route_drc_report]; set n [llength [regexp -all -inline {violation type} [read $f]]]; close $f
}
puts "route violations $n"
write_def mult8.def
write_verilog mult8_pnr.v
```

- **읽기.** OpenROAD용 기술·셀 LEF(8.3), 세 코너의 Liberty(TT, SS 4.5 V 85 °C, FF 5.5 V −40 °C. 이름은
  `tt`, `ss`, `ff`), 넷리스트, 제약 조건, 세 RC 코너의 배선 RC(`openroad/etri05_rc_corners.tcl`: TT에는
  typical, SS에는 worst, FF에는 best RC)를 읽습니다. OpenROAD 26Q2까지는 `define_corners`로 코너를 정하고,
  그 뒤 버전(26Q4)은 이를 `define_scene`으로 바꿨습니다. 스크립트는 설치된 OpenROAD에 있는 쪽을 씁니다.
- **평면 배치.** `initialize_floorplan`은 셀 사용률 55 %가 되도록 `core` 사이트(라이브러리 셀 높이)
  행으로 정사각형 코어를 만들고, 전원 링을 놓을 24 µm 여백을 둡니다. `make_tracks`는 기술 LEF의
  피치로 배선 격자를 깔고, `place_pins`는 입출력 핀 34개를 경계에 나눠 놓습니다.
- **전원.** `pdngen`이 코어 둘레에 MET2/MET3 링을, 행마다 링까지 이어지는 MET1 레일(셀 자체의 VDD/VSS 레일
  위)을, 코어를 가로지르며 링에 붙는 가로 MET3 띠를 그립니다. 셀 위에 MET2 띠는 두지 않습니다. 셀 입력 핀은
  MET2에서 접근하므로 MET2 띠가 일부 핀을 덮어 버리기 때문입니다.
- **셀 배치.** `global_placement`가 배선이 짧아지도록 셀을 퍼뜨리고, `repair_design`이 버퍼로 전이 시간·부하
  한계를 맞추며, `detailed_placement`가 셀을 모두 합법적인 사이트에 맞춥니다.
- **클록 트리.** `clock_tree_synthesis`가 `CLKBUFX*` 셀로 버퍼 트리를 만들어 모든 플립플롭에 클록이 거의
  같은 시각에 닿게 합니다. 여기서부터 클록은 *전파(propagated)* 클록입니다. 이상적인 에지 대신 트리를
  지나 실제로 도착하는 시각을 씁니다.
- **hold 보정.** `repair_timing -hold`가 데이터가 너무 일찍 오는 경로에 지연 버퍼를 넣습니다. 세 코너를 한꺼번에
  봅니다. 특히 느린 코너가 중요합니다. SS에서는 클록 트리가 느려서, TT에서는 괜찮은 입력 경로가 SS에서는
  플립플롭에 너무 빨리 도착할 수 있습니다(비동기 리셋 `rst_n`이 그런 경로입니다).
- **필러.** `filler_placement`가 빈 사이트를 `FILLX*`로 채워 웰과 레일이 끊기지 않게 합니다.
- **배선.** `global_route`가 넷마다 대략의 격자 경로를 정하고, `detailed_route`가 MET2(세로)와 MET3(가로)에
  정확한 배선과 비아를 그립니다. MET1은 셀 내부용으로 남기고, 핀에는 핀의 MET1 위에 VIA1을 내려 접근합니다.
  배선 층 범위는 `set_routing_layers`로 한 번 정합니다. OpenROAD 26Q2 이후 버전은 이 값을 상세 배선에도 쓰고
  `detailed_route`의 예전 `-bottom_routing_layer`/`-top_routing_layer` 옵션을 주면 멈춥니다. 그 전 버전은 이
  옵션이 있어야 MET1을 배선에 쓰지 않으므로, 스크립트는 옵션을 받는 `detailed_route`에만 넘깁니다.
- **결과.** 코너별 슬랙(전역 배선으로 추정한 배선)을 출력하고 DEF와 넷리스트를 씁니다.

### 8.3 OpenROAD용으로 만든 LEF 두 개

상세 배선기(TritonRoute)는 ETRI LEF가 다른 형식으로 적었거나 적지 않은 내용 세 가지를 요구합니다. 그래서
패키지는 `openroad/`에 OpenROAD용 LEF 사본을 둡니다(`lef/`의 원본은 그대로입니다). 숫자는 모두 ETRI LEF와
ETRI DRC 규칙에서 가져왔고, 지어낸 값은 없습니다.

| 파일 | 바꾼 내용 | 이유 |
|---|---|---|
| `etri05_tech_openroad.lef` | POLY1에 걸친 콘택 비아 규칙을 빼고, 남은 비아 규칙마다 그 규칙의 컷 크기와 둘러싸기 값으로 고정 비아(`VIA1_C`, `VIA2_C`)를 하나씩 더함 | TritonRoute는 금속층에서만 배선하고 층 쌍마다 단일 컷 비아가 필요함 |
| `etri05_tech_openroad.lef` | VIA2에 `SPACING 0.6 LAYER VIA1`(과 `SAMENET` 판)을 더함 | ETRI 규칙 11.VIA2.S: VIA2와 VIA1 간격 ≥ 0.6 µm, 적층 금지. ETRI LEF에는 이 규칙이 없음 |
| `etri05_std_openroad.lef` | `LAYER VIA1 SPACING 0.6`으로 적힌 셀 장애물(MET1 아래 콘택)을 일반 VIA1 장애물로 바꾸고, 사방으로 0.2 µm씩 줄임 | ETRI 규칙 9.VIA1.S: VIA1과 콘택 간격 ≥ 0.6 µm. 배선기는 장애물에 적힌 0.6을 무시하고 자체 VIA1 간격 0.8 µm를 적용해 일부 입력 핀에 합법적인 비아 자리가 없어짐. 줄인 장애물에서 0.8 µm 떨어지면 실제 콘택에서 정확히 0.6 µm 떨어짐 |

### 8.4 결과

| 항목 | 결과 |
|---|---|
| 다이 | ? µm × ? µm, 행 0개 |
| 배치된 요소 | ?개: 합성한 셀 348개, 클록 버퍼 0개, hold·보정 버퍼 0개, 필러 0개 |
| 신호 넷 | 0개, MET2와 MET3로 배선 |
| 전체 배선 | ? mm, ? pF (typical RC) |
| 상세 배선 위반 | ? |
| OpenROAD 슬랙, TT (setup / hold) | ? ns / ? ns |
| OpenROAD 슬랙, SS (setup / hold) | ? ns / ? ns |
| OpenROAD 슬랙, FF (setup / hold) | ? ns / ? ns |

`pnr.log`의 끝부분입니다. 마지막 상세 배선 단계와 `pnr.tcl`이 출력한 요약 줄이 있습니다.

```text

```

`Total wire length`는 층별로 나뉩니다. 배선은 모두 MET2와 MET3에 있고, MET1에는 배선이 없습니다. 배선기는 핀마다 VIA1만 내려 놓습니다.
비아 요약(up-via summary)은 VIA1(MET1 → MET2)과 VIA2(MET2 → MET3) 개수입니다. OpenROAD의 슬랙은 전역 배선으로
추정한 배선을 씁니다. 11장에서 실제 배선의 SPEF로 OpenSTA가 다시 계산한 값이 믿을 값입니다.

![배치·배선을 마친 곱셈기 (mult8.gds, 패키지 층 파일로 KLayout에서 연 모습)](figures/mult8_layout.png)

셀 행은 가로로 놓여 있습니다. 초록 활성 영역과 붉은 게이트가 트랜지스터이고, 파란 MET1은 셀 내부 배선,
자홍색 MET2와 청록색 MET3이 신호 배선입니다. 바깥 MET2/MET3 링과 띠가 VDD와 VSS를 나릅니다. 가운데를 확대하면
다음과 같습니다.

![블록 가운데 확대](figures/mult8_zoom.png)

DEF는 같은 레이아웃을 글로 적은 것입니다. 다이, 행, 배치된 셀 하나하나, 배선 하나하나가 들어 있습니다.

```text
...
...
```

`DIEAREA`와 좌표의 단위는 1/1000 µm입니다. `ROW` 줄은 원점, 방향(N 또는 뒤집은 FS), 사이트 수를 줍니다.
요소(component)마다 셀 종류와 위치가 있고, 넷마다 연결된 핀과 배선 조각이 있습니다. 예를 들어
`MET2 ( x y ) ( * y2 )`는 세로 MET2 배선이고, `*`는 앞 좌표를 그대로 쓴다는 뜻입니다.

OpenROAD 자체 화면으로 보려면 `$OPENROAD -gui`를 실행하고 Tcl 콘솔에서 `read_lef …; read_def mult8.def`
(8.3의 LEF 두 개)를 입력합니다.

### 8.5 배선 후 수리 (`fix_via_stack.py`)

OpenROAD 상세 배선기는 자체 보고서(`route_drc.rpt`)에는 나오지 않지만 ETRI DRC 규칙이 금지하는 오류 두 가지를
남길 수 있습니다.

- 셀 핀 위 같은 넷의 VIA1과 겹치거나 너무 가까운 VIA2 (규칙 11.VIA2.S: VIA2는 VIA1 위에 쌓을 수 없음).
  OpenROAD 26Q2와 26Q4에서 나오고, 그 전 버전에서도 드물게 나옵니다.
- 한 넷의 MET2·MET3 안에 금속 간격보다 좁은 홈 (26Q4에서 VIA2 옆의 짧은 MET3 꺾임).

그래서 `run.sh`는 배선기가 쓴 DEF를 `mult8_route.def`로 남기고, GDS와 SPEF를 만들기 전에 `fix_via_stack.py`로
수리한 `mult8.def`를 씁니다. 스크립트는 `def2gds.py`로 레이아웃을 만든 뒤, VIA2(또는 핀 위에 머무는 범위에서
VIA1)를 짧게 직선으로 옮기고 원래 자리까지 MET2·MET3 연결선을 잇습니다. 홈은 작은 사각형으로 메웁니다. 주변
레이아웃에 간격·홈·컨택 간격 오류나 다른 넷과의 단락이 새로 생기지 않을 때만 변경을 채택합니다. 규칙값은
OpenROAD용 LEF와 레이어맵에서 읽습니다. 고칠 것이 없으면 `mult8.def`는 `mult8_route.def`와 똑같고, 고치지 못한
것이 남으면 스크립트가 `run.sh`를 멈춥니다. 수리한 블록은 9–11장에서 다른 결과와 똑같이 검사하며, 최종 판정은
ETRI Calibre 또는 Assura 덱입니다.

## 9. DRC (magic)

### 9.1 셀 하나

```tcl
# magic (batch): DRC and extraction of the NAND2X1 cell with the package technology
load NAND2X1
select top cell
drc check
drc catchup
puts "DRC errors: [drc listall count total]"
extract all
ext2spice lvs
ext2spice -o NAND2X1.spice
quit -noprompt
```

```bash
magic -dnull -noconsole -rcfile ../../magic/etri05.magicrc magic_nand2.tcl > magic_nand2.log
```

DRC 오류는 0개입니다. `-dnull -noconsole`은 창 없이 magic을 돌리는 옵션이고, rc 파일이 패키지 공정
파일과 셀 라이브러리를 불러옵니다. 창을 띄워 작업하려면 `magic -rcfile ../../magic/etri05.magicrc NAND2X1`로
시작하세요(셀 경계층을 숨기려면 `see no boundary`를 입력합니다).

![magic에서 연 NAND2X1: 오른쪽은 층 팔레트, 위쪽 막대에 DRC 상태](figures/gui_magic.png)

### 9.2 블록 전체

```tcl
# magic (batch): read the routed mult8 GDS, run DRC on the whole block, extract it for LVS
gds read mult8.gds
load mult8
select top cell
drc check
drc catchup
puts "DRC errors: [drc listall count total]"
extract all
ext2spice lvs
ext2spice -o mult8_ext.spice
quit -noprompt
```

```bash
magic -dnull -noconsole -rcfile ../../magic/etri05.magicrc magic_block.tcl > magic_block.log
```

배치·배선한 곱셈기의 DRC 오류는 None개입니다. 같은 스크립트가 LVS를 위해 블록의 트랜지스터와 연결을
`mult8_ext.spice`로 추출합니다. magic 규칙은 ETRI 규칙의 일부(폭, 간격, 감쌈)이며, 사인오프 DRC는 ETRI
Calibre 덱으로 합니다.

## 10. LVS (netgen)

### 10.1 셀 하나

```bash
netgen -batch lvs "NAND2X1.spice NAND2X1" "../../spice/etri05_12t.spice NAND2X1" ../../netgen/etri05_setup.tcl lvs_nand2.out
```

결과: `Circuits match uniquely`. magic이 추출한 레이아웃 넷리스트는 다음과 같습니다.

```spice
* NGSPICE file created from NAND2X1.ext - technology: etri05

.global VSUBS 

.subckt NAND2X1 B VSS Y A VDD
M1000 VSS B a_375_190# VSS nmos4 w=6u l=0.5u
+  ad=16.5p pd=17.5u as=6.3p ps=8.1u
M1001 Y A VDD VDD pmos4 w=6u l=0.5u
+  ad=6.3p pd=8.1u as=15.3p ps=17.1u
M1002 a_375_190# A Y VSS nmos4 w=6u l=0.5u
+  ad=6.3p pd=8.1u as=16.5p ps=17.5u
M1003 VDD B Y VDD pmos4 w=6u l=0.5u
+  ad=15.3p pd=17.1u as=6.3p ps=8.1u
.ends
```

`M` 줄 하나가 트랜지스터 하나입니다. 드레인, 게이트, 소스, 몸체, 모델, 폭과 길이 순서이고, `ad/as/pd/ps`는
레이아웃에서 잰 드레인·소스 면적과 둘레입니다. netgen이 이 트랜지스터 네 개를 NAND2X1 회로도와 짝짓습니다.

### 10.2 블록 전체

P&R에서 나온 넷리스트는 전원 핀이 없는 Verilog라서, 먼저 VDD와 VSS를 연결한 SPICE로 바꿉니다.

```bash
python3 verilog2spice.py mult8_pnr.v ../../spice/etri05_12t.spice mult8 > mult8_pnr.spice
netgen -batch source netgen_block.tcl
```

```text

```

```tcl
# netgen: layout netlist of the routed block vs the routed gate netlist (cells from the package SPICE)
# mult8_pnr.spice is mult8_pnr.v with the power pins connected (verilog2spice.py); the filler cells in it have
# no devices and are flattened away by netgen
set lay [readnet spice mult8_ext.spice]
set sch [readnet spice ../../spice/etri05_12t.spice]
readnet spice mult8_pnr.spice $sch
# logically interchangeable inputs: some cells draw their series stacks in another order than the
# schematic, so netgen may pair A with B inside the cell; declaring the inputs permutable keeps the block level
# comparison consistent
foreach {cell groups} {NAND2X1 {{A B}} NOR2X1 {{A B}} AND2X1 {{A B}} OR2X1 {{A B}} XOR2X1 {{A B}} XNOR2X1 {{A B}}
                       NAND3X1 {{A B C}} NOR3X1 {{A B C}} AOI21X1 {{A B}} OAI21X1 {{A B}}
                       AOI22X1 {{A B} {C D}} OAI22X1 {{A B} {C D}}} {
  foreach g $groups {
    foreach p [lrange $g 1 end] {
      foreach f [list $lay $sch] { catch {permute "$cell $f" [lindex $g 0] $p} }
    }
  }
}
lvs "$lay mult8" "$sch mult8" ../../netgen/etri05_setup.tcl lvs_block.out
```

설정 두 가지가 중요합니다.
- 필러 셀은 넷리스트에 있지만 트랜지스터가 없습니다. netgen이 평탄화해서 없앱니다(로그의 "Flattening unmatched
  subcell FILLX4 …"는 정상입니다).
- 서로 바꿔도 되는 입력을 순서 교환 가능(permutable)으로 지정합니다. 몇몇 셀은 직렬 트랜지스터를 회로도와
  다른 순서로 그려서 netgen이 셀 안에서 A와 B를 바꿔 짝지을 수 있는데, 이 설정이 있어야 블록 비교가 어긋나지
  않습니다.

결과: `None`.

```text

```

왼쪽 열이 레이아웃, 오른쪽 열이 넷리스트입니다. 셀 종류별 개수, 소자 수, 넷 수가 모두 같습니다.

## 11. 배선 기생 성분과 배치 후 타이밍

### 11.1 SPEF

```text
...
```

SPEF 파일은 `def2spef.py`(8.1)가 만듭니다. 머리말에는 단위(ns, pF, Ω)가 있습니다. `*D_NET` 하나가 넷 하나이고
배선 전체 용량이 함께 적혀 있습니다.
- `*CONN`: 넷이 연결하는 핀(`*I`는 셀 핀, `*P`는 포트. 방향 `O`는 넷을 구동, `I`는 부하)
- `*CAP`: 배선 트리의 마디마다의 용량
- `*RES`: 마디 사이의 저항(배선 조각 또는 비아)

마디 이름은 `넷:번호`이고, 핀 위의 마디는 핀 이름을 씁니다. 핀 용량은 파일에 없고 Liberty에 남아 있습니다
(`PIN_CAP NONE`).

파일은 ETRI 금속 적층의 RC 코너마다 하나씩입니다(`openroad/etri05_rc_<corner>.tcl`): typical, best(금속이
두꺼워 R이 낮지만 기판에서 더 높음), worst(금속이 얇아 R이 높지만 기판에 더 가까움). 두께와 높이가 함께
움직이므로 코너 사이에서 커패시턴스는 저항보다 훨씬 적게 바뀝니다. 세 파일의 배선 전체 C는 11.2의 표에
있습니다.

### 11.2 배선을 넣은 타이밍

```bash
for p in "tt typical" "ss_4p50v_85c worst" "ff_5p50v_m40c best"; do
  set -- $p
  LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_$1.lib NETLIST=mult8_pnr.v SPEF=mult8_$2.spef \
    sta -no_splash -exit sta.tcl > sta_post_$1.rpt
done
```

| 코너 / RC | 플립플롭 setup slack (ns) | 플립플롭 hold slack (ns) | 최악 setup (ns) | 최악 hold (ns) | 배선 C (pF) |
|---|---|---|---|---|---|


TT에서 배선 때문에 setup 여유가 ? ns 줄었습니다. 느린 코너에서도 곱셈기는 약 ? MHz까지
동작합니다. OpenSTA가 보고한 TT의 임계 경로는 다음과 같습니다.

```text

```

읽는 법은 이렇습니다. 한 줄이 경로 위의 핀 하나입니다.
- `Cap`: 구동 핀이 보는 부하(셀 입력과 배선, pF)
- `Slew`: 그 지점의 전이 시간
- `Delay`: 그 셀이나 배선이 더한 시간
- `Time`: 누적 시간

경로는 플립플롭의 클록 핀(`CLK` → `Q`)에서 시작해 곱셈 논리를 지나 출력 플립플롭의 `D` 핀에서 끝납니다.
뒷부분은 데이터가 와야 하는 시각, 곧 다음 클록 에지에서 플립플롭 setup 시간을 뺀 값입니다.
slack = 요구 시각 − 도착 시각입니다.

## 12. 트랜지스터 수준에서 셀 보기 (ngspice)

`inv_delay.sp`는 INVX1을 ETRI 추출 넷리스트와 ETRI TT 모델로 시뮬레이션합니다. 조건은 Liberty 표의 한 지점
(입력 전이 0.7 ns, 부하 0.0522 pF)입니다.

```spice
* INVX1 (ETRI PEX netlist) delay at 0.7 ns input slew and 0.0522 pF load, TT 5 V 25 C
.lib '../../spice/models/05cmos_mosfet_corner.lib' TT
.include '../../spice/pex/INVX1.pex.spice'
.temp 25
VDD vdd 0 5
* 0.7 ns 20-80 % slew = 1.1667 ns 0-100 % ramp
VIN a 0 PULSE(0 5 2n 1.1667n 1.1667n 10n 24n)
* PEX pin order: A VDD VSS Y
X1 a vdd 0 y INVX1
CL y 0 0.0522p
.tran 0.005n 26n
.meas tran tphl TRIG v(a) VAL=2.5 RISE=1 TARG v(y) VAL=2.5 FALL=1
.meas tran tplh TRIG v(a) VAL=2.5 FALL=1 TARG v(y) VAL=2.5 RISE=1
.control
run
wrdata inv_delay.dat v(a) v(y)
.endc
.end
```

```bash
ngspice -b inv_delay.sp > inv_delay.log
```

| | ngspice (ns) | Liberty TT (ns) | 차이 |
|---|---|---|---|
| 하강 지연 (tpHL) | 0.408 | 0.426 | −4.2 % |
| 상승 지연 (tpLH) | 0.469 | 0.493 | −4.8 % |

![ngspice의 INVX1 입력과 출력](figures/inv_delay.png)

지연은 Liberty와 같이 입력과 출력의 50 % 지점 사이에서 잽니다. ETRI 모델은 ACM=2를 쓰는 HSPICE 모델 카드인데
ngspice에는 ACM이 없습니다. 그래서 회로도 넷리스트 `spice/etri05_12t.spice`에 접합 면적과 둘레를 직접 적어
두었고, 추출 넷리스트에는 접합 용량이 이미 들어 있습니다. `spice/tb/`에는 셀마다 기능 테스트벤치가 있습니다
(`ngspice -b tb_NAND2X1_pex.sp`).

## 13. 레이아웃 보기 (KLayout)

```bash
klayout -l ../../klayout/etri05.lyp mult8.gds
```

![배치·배선한 곱셈기를 연 KLayout: 왼쪽은 셀 목록, 오른쪽은 이름이 붙은 층 목록](figures/gui_klayout.png)

오른쪽 층 목록은 `etri05.lyp`에서 옵니다. 층을 누르면 숨기고, 오른쪽 클릭 → "Show only selected"로 한 층만 볼
수 있습니다. 왼쪽 셀 목록에는 블록에 놓인 라이브러리 셀이 나옵니다. 이 안내서의 그림은 `klayout_view.py`가
KLayout Python 모듈로 만든 것입니다(`python3 klayout_view.py`).

## 14. 문제 해결

| 문제 | 해결 방법 |
|---|---|
| 이메일에 zip을 첨부하면 거부됨 | Gmail 등은 zip 안의 `.lib` 파일도 막습니다. 파일 공유 링크로 보내세요 |
| `netgen`이 `libtcl`을 찾지 못함 | Tcl 라이브러리 폴더를 `LD_LIBRARY_PATH`에 추가하세요 |
| `sta: command not found` | OpenSTA는 배포판 패키지가 없는 경우가 많습니다. 소스에서 빌드한 뒤 `STA`를 지정하세요 |
| OpenSTA가 Yosys 넷리스트에서 문법 오류를 냄 | `write_verilog` 앞에 `splitnets`와 `opt_clean -purge`를 두세요 (5장) |
| magic에서 셀이 검게 보임 | 셀 경계층이 위에 그려진 것입니다. `see no boundary`를 입력하세요 |
| magic이 셀을 찾지 못함 | `-rcfile ../../magic/etri05.magicrc`로 시작하세요 |
| ngspice가 `acm` 관련 경고를 냄 | 정상입니다. 모델이 HSPICE ACM=2 형식이기 때문입니다. 위처럼 패키지 넷리스트를 쓰세요 |
| 블록 LVS가 디캡이나 입력 순서 때문에 불일치 | `netgen_block.tcl`을 그대로 쓰세요 (10.2절) |
| 툴마다 slack이 다름 | 먼저 배선 모델(없음, SPEF, 층별 RC)이 같은지 비교하세요 |

## 부록 A. 셀 목록

| 셀 | 기능 (Liberty) | 면적 (µm²) |
|---|---|---|
| INVX1 | Y = (!A) | 230.4 |
| INVX2 | Y = (!A) | 345.6 |
| INVX4 | Y = (!A) | 576.0 |
| INVX8 | Y = (!A) | 921.6 |
| BUFX2 | Y = (A) | 345.6 |
| BUFX4 | Y = (A) | 460.8 |
| CLKBUFX1 | Y = (A) | 576.0 |
| CLKBUFX2 | Y = (A) | 921.6 |
| CLKBUFX4 | Y = (A) | 1152.0 |
| NAND2X1 | Y = (!(A & B)) | 345.6 |
| NAND3X1 | Y = !(A & B & C) | 460.8 |
| NOR2X1 | Y = (!(A + B)) | 345.6 |
| NOR3X1 | Y = !(A + B + C) | 460.8 |
| AND2X1 | Y = (A & B) | 460.8 |
| AND2X2 | Y = (A & B) | 576.0 |
| OR2X1 | Y = (A + B) | 460.8 |
| OR2X2 | Y = (A + B) | 576.0 |
| XOR2X1 | Y = (A ^ B) | 691.2 |
| XNOR2X1 | Y = (!(A ^ B)) | 691.2 |
| AOI21X1 | Y = !((A & B)+C) | 460.8 |
| AOI22X1 | Y = (!((A & B) + (C & D))) | 576.0 |
| OAI21X1 | Y = (!((A+B) & C)) | 460.8 |
| OAI22X1 | Y = (!((A + B) & (C + D))) | 576.0 |
| MUX2X1 | Y = (((!A)&S)+((!B)&(!S))) | 576.0 |
| HAX1 | S = ((A ^ B)); CO = ((A & B)) | 806.4 |
| FAX1 | S = (A ^ B ^ CI); CO = ((A & B) + (B & CI) + (A & CI)) | 1497.6 |
| TBUFX1 | Y = !A | 460.8 |
| TBUFX2 | Y = !A | 576.0 |
| LATCHX1 | Q = IQ | 691.2 |
| DFFPOSX1 | Q = IQ | 1267.2 |
| DFFNEGX1 | Q = IQ | 1267.2 |
| DFFSRX1 | Q = IQ | 2188.8 |
| TIEHIX1 | Y = 1 | 230.4 |
| TIELOX1 | Y = 0 | 230.4 |
| FILLX1 | — | 115.2 |
| FILLX2 | — | 230.4 |
| FILLX3 | — | 345.6 |
| FILLX4 | — | 460.8 |

## 부록 B. run.sh 출력

```text
== 1 RTL simulation (Yosys sim)
== 2 synthesis (Yosys)
      348  2.2E+05 cells
   Chip area for module '\mult8': 220377.600000
== 3 gate-level simulation (Yosys sim)
compared 40 clock edges, signals p, ok, err: identical
== 4 static timing before layout (OpenSTA): TT, SS, FF
tt worst setup slack 23.680 worst hold slack 2.856 reg-to-reg setup slack 23.680 reg-to-reg hold slack 2.856 
ss_4p50v_85c worst setup slack 14.595 worst hold slack 2.999 reg-to-reg setup slack 14.595 reg-to-reg hold slack 3.820 
ff_5p50v_m40c worst setup slack 30.245 worst hold slack 2.161 reg-to-reg setup slack 30.245 reg-to-reg hold slack 2.161 
== 5 cell simulation (ngspice)
tphl                =  4.07830e-10 targ=  2.99118e-09 trig=  2.58335e-09
tplh                =  4.69198e-10 targ=  1.42192e-08 trig=  1.37501e-08
== 6 cell DRC and extraction (magic)
DRC errors: 0
== 7 cell LVS (netgen)
Final result: Circuits match uniquely.
== 8 place and route (OpenROAD)
OpenROAD (set OPENROAD) or openroad/etri05_rc_corners.tcl not found: using the routed layout that comes with the package
== 12 layout pictures (KLayout Python module)
wrote nand2x1.png
```

## 부록 C. 예제 파일

예제의 소스 파일은 모두 이 안내서에 실려 있습니다. 같은 파일을 단계별 폴더로 나눈 묶음이 공개 저장소의
`examples/mult8/`와 릴리스마다 붙는 `ADLab_ETRI05_OpenFlow_guide_examples_v<버전>.zip`에 있습니다
(https://github.com/j1-nam-seoultech/ADLab-ETRI05-OpenFlow/releases). 빌드한 패키지에서는 이미 `examples/mult8/`에 한 폴더로 들어 있고, zip을 받았다면
`install.sh <패키지 폴더>`로 그 자리에 복사할 수 있습니다(`inv_delay.sp`의 전이 시간과 부하는 내 TT Liberty에서 채움).

| 폴더 | 파일 | 장 |
|---|---|---|
| `rtl/` | `mult8.v`, `tb_mult8.v` | 3, 4 |
| `constraints/` | `mult8.sdc` | 7.1 |
| `synthesis/` | `synth.tcl` | 5 |
| `simulation/` | `gate_sim.ys`, `vcd_compare.py`, `inv_delay.sp` | 6, 12 |
| `timing/` | `sta.tcl` | 7, 11 |
| `pnr/` | `pnr.tcl`, `fix_via_stack.py`, `def2gds.py`, `def2spef.py` | 8 |
| `verification/` | `magic_nand2.tcl`, `magic_block.tcl`, `verilog2spice.py`, `netgen_block.tcl` | 9, 10 |
| `view/` | `klayout_view.py` | 13 |
| `.` | `run.sh`, `install.sh` | 1.2 |
