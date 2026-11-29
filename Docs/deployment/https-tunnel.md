# HTTPS cho demo bằng ngrok (domain miễn phí cố định)

Mục đích: đáp ứng yêu cầu NFR-04 / UQ-03 (giao tiếp mã hoá HTTPS/TLS ≥ 1.2) ở mức demo, không cần mua máy chủ hay tên miền.
Cách làm: ngrok mở một đường hầm từ địa chỉ `https://<tên>.ngrok-free.dev` về API Gateway cổng 8080 trên máy chạy Docker. Phần TLS do ngrok kết thúc (terminate) ở phía internet; đoạn từ ngrok về `localhost:8080` vẫn là HTTP trong máy.

> Mô tả đúng khi báo cáo: "HTTPS qua đường hầm ngrok cho bản demo". Không ghi là đã triển khai HTTPS trên máy chủ riêng. Triển khai thật (Nginx/Caddy trên VPS, theo `deployment-guide.md`) là bước sau.

## 1. Chuẩn bị một lần

1. Tạo tài khoản miễn phí tại ngrok.com và đăng nhập dashboard.
2. Mục Domains: nhận (claim) domain miễn phí cố định, ví dụ `skinning-silent-recopy.ngrok-free.dev` (tài khoản miễn phí được 1 domain; kiểm tra lại giới hạn hiện hành trong dashboard).
3. Lấy authtoken ở mục Your Authtoken. **Không dán token vào repo, tài liệu hay chat.**
4. Cài ngrok và gắn token (PowerShell):

```powershell
winget install ngrok.ngrok
ngrok config add-authtoken <token-cua-anh>
```

Mở lại PowerShell sau khi cài để lệnh `ngrok` nhận được.

## 2. Mỗi lần demo

```powershell
cd D:\CNTT\XD_PMHDT\BTL\SmartHeritage
docker ps
powershell -ExecutionPolicy Bypass -File D:\CNTT\XD_PMHDT\Bat_HTTPS_v1.ps1 -Domain skinning-silent-recopy.ngrok-free.dev
```

Script kiểm tra: có lệnh `ngrok`, Gateway trả 200 tại `http://localhost:8080/api/heritage-sites`, rồi mở tunnel. Giữ cửa sổ PowerShell này mở suốt buổi demo.

## 3. Kiểm tra

```powershell
curl.exe -s https://skinning-silent-recopy.ngrok-free.dev/api/heritage-sites
curl.exe -sI https://skinning-silent-recopy.ngrok-free.dev/api/heritage-sites
```

Kết quả đúng: JSON danh sách di tích, và dòng đầu `HTTP/1.1 200 OK` (đây là giao thức giữa `curl` và ngrok).

Để lấy bằng chứng TLS, đo từ nơi không có phần mềm quét HTTPS chen giữa. Ví dụ từ container Docker (PowerShell):

```powershell
"" | docker run --rm -i alpine/openssl s_client -connect skinning-silent-recopy.ngrok-free.dev:443 -servername skinning-silent-recopy.ngrok-free.dev -brief
```

Kết quả đúng: `Protocol version: TLSv1.3` (hoặc `TLSv1.2`), `Peer certificate: CN=*.ngrok-free.dev`, `Verification: OK`.

Lưu ý: nếu đo trực tiếp bằng .NET hoặc `curl.exe` trên Windows mà thấy người cấp chứng chỉ là Avast (hoặc phần mềm diệt virus khác), đó là phần mềm bảo mật đang quét HTTPS, không phải chứng chỉ của ngrok; không dùng kết quả đó làm bằng chứng. Công cụ quét SSL Labs không dùng được với ngrok bản miễn phí (báo "Failed to communicate with the secure server").

## 4. Dùng địa chỉ HTTPS trong app và Web Admin

- **App Flutter:** nhập server là `https://skinning-silent-recopy.ngrok-free.dev` (không thêm cổng). Với máy ảo Android vẫn dùng được `http://10.0.2.2:8080` như cũ.
- **Web Admin:** nếu mở từ `http://localhost:5500` rồi gọi API qua địa chỉ HTTPS, trình duyệt kiểm tra CORS. Nếu thấy lỗi CORS trong Console, cần thêm origin `http://localhost:5500` vào cấu hình CORS của Gateway (việc đó phải qua PR).
- Bản miễn phí của ngrok có thể chèn trang cảnh báo cho truy cập bằng trình duyệt. Request từ app không dùng User-Agent trình duyệt nên thường không bị. Nếu API qua trình duyệt trả HTML cảnh báo thay vì JSON, thêm header `ngrok-skip-browser-warning: 1` vào request.

## 5. Giới hạn cần nói rõ

- Máy chạy Docker phải bật và có mạng; tắt máy hoặc đóng cửa sổ ngrok là mất địa chỉ.
- Bản miễn phí có giới hạn băng thông và số kết nối; không dùng để đo tải 500 VU qua tunnel (đo tải vẫn chạy trực tiếp vào `localhost:8080` như `load-test-w7.md`).
- Địa chỉ cố định nhưng là subdomain của ngrok, không phải tên miền riêng.
- Kết quả kiểm tra đã ghi vào `SRS.md` (NFR-04), Test Plan (TC-137, TC-138, mục 8.14) và Test Report (mục 4.9), ngày 29/11/2026.
