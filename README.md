# Mô Phỏng 3D Lắp Ráp BRM — Công Đoạn UOT · HFS VINA

> **Đơn vị:** HFS VINA – Innovation Team  
> **Tên đề án:** Cải tiến JIG lắp ráp BRM (`BRM 조립 JIG 개선`)  
> **Người đề xuất:** Nguyễn Hồng Quân (Innovation)  
> **Ngày đề xuất:** `12/10/2026`  
> **Tài liệu gốc:** `Innovation Team - Simualation Rev01.pptx`

---

## 1. Giới thiệu hệ thống mô phỏng
Dự án mô phỏng 3D toàn bộ quy trình vận chuyển và lắp ráp cụm **BRM** từ khu vực kiểm tra đầu vào **IQC (Tầng 2)** qua **Thang máy (T2 → T1)**, được xe tự hành **AGV (Tầng 1)** vận chuyển ra **Công đoạn UOT (Line 1–5, Máy 1–3)**, đồng thời so sánh trực tiếp 2 loại bàn thao tác:

1. **Bàn thao tác loại Cũ (Trước cải tiến):**
   - Khung nguyên khối cố định **90 × 110 × 100 cm**, chở 2 bộ BRM cạnh nhau.
   - Khi tới đầu Line UOT không thể đẩy lọt vào từng máy hoặc chỉnh cao độ, buộc **2 công nhân** phải hợp sức **bê nặng (Lift JIG)** từng cụm BRM vào Máy 1–3 để lắp ráp.
2. **Bàn thao tác loại Mới (Sau cải tiến):**
   - Gồm **2 xe độc lập (45 × 110 × 100 cm / xe)** ghép đôi bằng 2 chốt khóa liên kết để đi thang máy và **1 chuyến AGV** (`110 × 73 × 25 cm`).
   - Tại đầu Line UOT, **1 công nhân** mở chốt **tách đôi JIG**, đẩy thẳng từng xe vào vị trí Máy 1–3 và kích hoạt **hệ thống 4 Pít tông nâng hạ** cân chỉnh cao độ khớp với tủ máy UOT để đẩy trượt lắp ráp — **không cần bê nặng**, giảm 50% nhân lực (2 → 1 người) và rút ngắn thời gian thao tác (ST).

---

## 2. Hướng dẫn chạy mô phỏng

### Cách 1: Chạy bằng `Run_Simulation.bat` (Khuyên dùng)
* Nhấp đúp vào [`Run_Simulation.bat`](Run_Simulation.bat).
* Trình duyệt tự động mở cổng tổng tại **`http://localhost:8080/index.html`** (hỗ trợ cả Python HTTP server lẫn PowerShell built-in HTTP server).

### Cách 2: Mở trực tiếp file HTML
* Mở [`index.html`](index.html) hoặc [`simulation.html`](simulation.html) bằng Chrome / Microsoft Edge. Thư viện Three.js trong [`libs/`](libs/) hỗ trợ chạy offline 100%.

---

## 3. Cấu trúc thư mục

```text
3.Mô phỏng lắp ráp BRM UOT/
├── index.html                           # Cổng tổng (Portal) giới thiệu 2 loại bàn & quy trình
├── simulation.html                      # Mô phỏng 3D WebGL (Loại Cũ / Loại Mới / So sánh Song song)
├── brm_report.html                      # Báo cáo kỹ thuật chuẩn in A4 / Xuất PDF
├── Run_Simulation.bat                   # File khởi chạy 1 chạm trên Windows
├── README.md                            # Tài liệu hướng dẫn
├── Innovation Team - Simualation Rev01.pptx  # Tài liệu PPTX gốc
├── assets/                              # Ảnh thực tế trích xuất từ PPTX
└── libs/                                # Three.js & OrbitControls offline
    ├── three.min.js
    └── OrbitControls.js
```
