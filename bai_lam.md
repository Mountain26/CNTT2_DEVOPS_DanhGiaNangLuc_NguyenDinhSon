# Bài làm DevOps – ShopLite

Họ tên:
Mã sinh viên:
Lớp:
Repository: https://github.com/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon

## Pha 1 (không dùng AI) – tự đánh dấu phần đã push trước mốc 1

- [ ] 4.1.1 Git  - [ ] 4.1.2 Nginx  - [ ] 4.1.3 PostgreSQL
- [ ] 4.2.1 Dockerfile  - [ ] 4.2.2 docker-compose  - [ ] 4.2.3 CI

## Pha 2 (được dùng AI)

### Báo cáo sự cố hệ thống junior/

| # | Hiện tượng (lỗi gì, xem ở đâu) | Nguyên nhân | Cách sửa | Kiểm chứng bằng lệnh nào |
|---|---|---|---|---|
| 1 | PostgreSQL không khởi tạo được khi dùng `junior/.env.example`; kiểm tra `docker compose ... config` và `logs db`. | Compose đọc `POSTGRES_PASSWORD` nhưng tệp mẫu chỉ khai báo `DB_PASSWORD`. | Ánh xạ `POSTGRES_PASSWORD` của db và `DB_PASSWORD` của app từ cùng một khóa `DB_PASSWORD`; báo lỗi sớm nếu thiếu giá trị. | `docker compose -f junior/docker-compose.yml config --quiet`; kiểm tra db healthy và health của ứng dụng. |
| 2 | App không kết nối được PostgreSQL; xem `logs app`. | `DB_HOST=postgres` không trùng tên service `db`. | Dùng `DB_HOST=db`, `DB_PORT=5432`; giữ nguyên tên ba service. | `curl -f http://localhost:8080/actuator/health` có `components.db.status=UP`. |
| 3 | Nginx không đọc được cấu hình dạng `server { ... }`. | Mount tệp server vào `/etc/nginx/nginx.conf`, nơi cần cấu hình đầy đủ có khối `events` và `http`. | Mount vào `/etc/nginx/conf.d/default.conf`. | `docker compose -f junior/docker-compose.yml exec -T proxy nginx -t`. |
| 4 | Nginx không phân giải được upstream `shop-app`. | Không có service mang tên `shop-app`. | Đổi upstream thành `http://app:8080` và chờ app healthy trước khi khởi động proxy. | `curl -i http://localhost:8080/api/products` trả HTTP 200. |
| 5 | App có thể khởi động khi PostgreSQL chưa sẵn sàng trên volume mới. | `depends_on` dạng danh sách chỉ chờ container chạy, không chờ DB sẵn sàng. | Thêm healthcheck db bằng `pg_isready`, app bằng HTTP health; dùng `condition: service_healthy`. | `docker compose -f junior/docker-compose.yml up -d --build --wait`; db/app healthy và RestartCount của app bằng 0. |

#### Kiểm chứng thực tế trên máy làm bài

- Đã build image và khởi động project riêng `shoplite-phase2-check` trên volume mới, không dùng lại dữ liệu có sẵn.
- Cổng 8080 đang do `lms-fsb-local-api-1` sử dụng, nên kiểm thử với biến `PROXY_PORT=18091`; mặc định khi không đặt biến này vẫn là 8080 theo đề.
- `GET /api/products` qua proxy trả HTTP 200; `/actuator/health` có ứng dụng và PostgreSQL đều UP; `/api/version` trả `prod`.
- DB và app đều healthy; lần khởi động đầu app có RestartCount bằng 0; `nginx -t` thành công.
- Healthcheck DB dùng TCP `127.0.0.1`, tránh nhận nhầm PostgreSQL tạm thời chỉ mở Unix socket trong quá trình khởi tạo là DB đã sẵn sàng cho app.
- Đã tạo sản phẩm `phase2-persistence-check`, kiểm tra giữ dữ liệu sau `down` rồi `up` (không dùng `down -v`).

Lệnh nghiệm thu trên máy có cổng 8080 trống:

```sh
cp junior/.env.example junior/.env
docker compose -f junior/docker-compose.yml up -d --build --wait --wait-timeout 150
docker compose -f junior/docker-compose.yml ps
curl -f http://localhost:8080/api/products
curl -f http://localhost:8080/actuator/health
docker compose -f junior/docker-compose.yml exec -T proxy nginx -t
docker inspect shoplite-km-db-1 shoplite-km-app-1 --format '{{.Name}} health={{.State.Health.Status}} restarts={{.RestartCount}}'
```

Trên máy đang bận cổng 8080, dùng `PROXY_PORT=18091 docker compose ...` cho các lệnh Compose và đổi cổng curl tương ứng. Không commit tệp `junior/.env`.

### Pipeline phát hành (release.yml): lỗi đã sửa

| Lỗi ban đầu | Cách sửa |
|---|---|
| Theo dõi nhánh `release-*`, không phải tag. | Trigger `push.tags: ['release-*']`. |
| Java 11 không đáp ứng yêu cầu Java 17 của dự án. | Cài Temurin 17 và cache Gradle bằng `gradle/actions/setup-gradle`. |
| Chạy `./gradlew` ở gốc repository, nơi không có wrapper. | Chạy test trong `working-directory: app`. |
| Build ở gốc repository, không có Dockerfile. | Dùng build context `./app`. |
| Chưa cấp quyền ghi package cho GITHUB_TOKEN. | Khai báo `contents: read`, `packages: write`; đăng nhập ghcr.io bằng GITHUB_TOKEN. |
| Tên tài khoản có chữ hoa làm image reference không hợp lệ. | Chuyển repository owner sang chữ thường, tạo `ghcr.io/mountain26/shoplite-km:<tag>`. |
| Chưa kiểm tra tag có trỏ vào commit trên main. | Checkout đầy đủ lịch sử và dùng `git merge-base --is-ancestor "$GITHUB_SHA" origin/main` trước khi build/push. |

Pipeline test trước khi phát hành, gắn nhãn OCI liên kết source repository và commit, dùng cache Docker build giữa các lần chạy. Sau khi push, pipeline pull image bằng cấu hình Docker trống (không đăng nhập), chạy container với profile local và chờ health UP; thất bại ở bước này làm pipeline đỏ.

Image đã phát hành và kiểm thử đầy đủ: `ghcr.io/mountain26/shoplite-km:release-2`.

- Tag `release-2` trỏ vào commit `c20de69` trên main và đã push lên GitHub; giữ nguyên tag `release-1` của lần phát hành trước.
- CI: https://github.com/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon/actions/runs/46795297380 — success.
- Release: https://github.com/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon/actions/runs/46795304444 — success, gồm test, login GHCR, build, push và kiểm tra image công khai chạy thành công.
- GHCR manifest của tag trả HTTP 200 với token pull cấp cho client ẩn danh, không dùng tài khoản GitHub: image có thể truy cập công khai.
- Digest manifest: `sha256:3363040a4d4e501cf2681f4a28c20e7e8eeb862925966ddd105f8c193303e9b9`.
- Bước `Verify public image starts successfully` trên runner GitHub đã thành công: pull ẩn danh, chạy image với `SPRING_PROFILES_ACTIVE=local`, health có status UP, sau đó dọn container.
- Docker Desktop trên máy làm bài bị kẹt tải layer lớn qua proxy; thử tải trực tiếp cũng timeout. Vì vậy kiểm chứng chạy image GHCR được thực hiện trên runner GitHub, không ghi nhận nhầm lần pull local bị hủy là thành công. Kiểm thử hệ thống Compose nêu trên vẫn được thực hiện trực tiếp trên máy làm bài.

Lệnh chạy image phát hành:

```sh
docker run --rm -p 8080:8080 -e SPRING_PROFILES_ACTIVE=local ghcr.io/mountain26/shoplite-km:release-2
curl -f http://localhost:8080/actuator/health
```

### Nhật ký dùng AI

| # | Bạn hỏi AI điều gì | AI gợi ý gì | Bạn giữ / sửa / bỏ, vì sao |
|---|---|---|---|
| 1 | Triển khai Phase 2 theo đề ShopLite. | Đồng bộ mật khẩu DB, sửa DNS của app/upstream và đường dẫn mount cấu hình Nginx. | Áp dụng sau khi đối chiếu tên service, khóa trong `.env.example` và cấu trúc cấu hình Nginx; kiểm chứng bằng config, nginx -t và HTTP qua proxy. |
| 2 | Bảo đảm lần khởi động đầu trên volume trống không phải restart app. | Healthcheck db/app và depends_on với service_healthy. | Áp dụng và kiểm chứng DB/app healthy, RestartCount của app bằng 0. Không chỉ dùng restart policy để che lỗi khởi động sớm. |
| 3 | Sửa pipeline phát hành theo tag release-*. | Sửa trigger, JDK, working directory, build context, quyền package và tên image chữ thường; kiểm tra tag thuộc main. | Áp dụng; CI và release đã xanh trên GitHub. Kiểm tra manifest GHCR bằng kết nối ẩn danh trả HTTP 200, không chỉ kết luận từ trạng thái push thành công. |
| 4 | Kiểm thử trên máy đang có ứng dụng khác chiếm cổng 8080. | Cho phép ghi đè PROXY_PORT, mặc định vẫn 8080. | Dùng 18091 trong project kiểm thử riêng; giữ cổng mặc định theo đề và không dừng ứng dụng LMS. |
| 5 | Kiểm tra image đã phát hành khi tải layer lớn trên máy bị timeout. | Bổ sung bước pull ẩn danh và chạy healthcheck ngay trên runner GitHub sau khi push image. | Áp dụng vào pipeline, phát hành release-2; bước kiểm thử image và toàn bộ pipeline đều thành công. Ghi rõ giới hạn mạng local thay vì coi lần pull local bị hủy là đã đạt. |
