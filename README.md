# Fairyland Online Coaching

A coaching institute app with a Flutter client and Java microservices. Students buy a course with Razorpay, then open it only between the course start and end. Each course is a folder of subjects. Each subject holds materials, live classes, recordings, and quizzes.

## Roles

- **Super Admin** creates Admins, Teachers, and Students, and can see courses and payments. Local test accounts are inserted from PostgreSQL seed files.
- **Admin** creates Teachers and Students, publishes courses, sets start and end times, assigns teachers, and posts announcements.
- **Teacher** works only on assigned courses: subject folders, live classes, recordings, quizzes, announcements, and chat.
- **Student** buys a course, then joins live class, downloads recordings, takes quizzes, reads announcements, and chats.

A student is enrolled only after Razorpay confirms the payment. Materials, live join, recording download, and quizzes stay closed until the current time is between `startAt` and `endAt`. A live class must be scheduled inside that window.

## Services

| Service | Port | Responsibility |
| --- | --- | --- |
| API gateway | 9080 on this PC | Checks the JWT and routes the app |
| Identity | 8081 | Login, refresh tokens, four roles |
| Academic | 8082 | Courses, subject folders, materials, announcements, enrollment |
| Billing | 8083 | Razorpay orders, checkout verification, webhook |
| Classroom | 8084 | LiveKit tokens, class schedule, recordings, download log |
| Assessment | 8085 | Quizzes and scores |
| Communication | 8086 | Course chat, in-app notices, email |

Postgres keeps every service table in one database named fairylandb. Schema import files, demo data, and ready-to-run queries are in `infra/postgres`. See `infra/postgres/DATABASE.md`. RabbitMQ carries payment, announcement, class, quiz, and welcome events. Files go to the S3 bucket (local MinIO), and each file row stores the bucket and `s3://` location. LiveKit hosts the live rooms.

The app sends the Razorpay checkout signature to `POST /api/payments/verify`, which enrolls the student on this machine. `POST /api/payments/webhook/razorpay` does the same when Razorpay can reach the server. Both paths are idempotent.

## Run with Docker

From `infra`, with Docker installed:

```bash
docker compose up --build
```

Optional overrides live in `.env.example`. Copy it to `.env` beside the compose file, or export the variables before starting.

Local test accounts are inserted by `infra/postgres/process_test_data.ps1` (fresh Docker volumes load `seed_test_data.sql` automatically). Account emails and passwords live in those SQL files.

To create a Super Admin from environment variables instead, set `SUPER_ADMIN_EMAIL` and `SUPER_ADMIN_PASSWORD` before identity starts. The password is not reset after the account exists.

Other local addresses:

- RabbitMQ management: http://localhost:15672 (`fairyland` / `fairyland`)
- MinIO console: http://localhost:9001 (`fairyland` / `fairyland-secret`)
- LiveKit signaling: `ws://localhost:7880`

The Java source targets Java 17 so it builds on JDK 17 or 21. The service images run on Eclipse Temurin 21.

## Run the services on the host

Start Postgres, RabbitMQ, MinIO, and LiveKit first (the compose file can start only those, or you can `docker compose up postgres rabbitmq minio minio-init livekit`). Then, from a JDK 17+ shell:

```powershell
.\scripts\start-services.ps1
```

The script on this machine points `JAVA_HOME` at `C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot`. Maven on the PATH may still be configured for Java 8, so the script sets the JDK for each window.

Gateway base URL: `http://localhost:9080`. Port 8080 on this PC is already used by EnterpriseDB PEM Apache, so Docker publishes the gateway on 9080.

## Razorpay test mode

1. Create test API keys in the Razorpay dashboard.
2. Set `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, and `RAZORPAY_WEBHOOK_SECRET` for the billing service.
3. Restart billing. Until the key id starts with `rzp_`, the buy button returns a clear error.
4. Pay with Razorpay's test cards or UPI. The app verifies the checkout signature and opens enrollment.

Prices are INR. The minimum course price is 1.

## Live classes

LiveKit dev credentials match `infra/livekit/livekit.yaml`:

- Key: `devkey`
- Secret: `devsecret-devsecret-devsecret-devsecret`

`LIVEKIT_PUBLIC_URL` defaults to `ws://10.0.2.2:7880` so the Android emulator can reach LiveKit on the host. A physical phone needs this computer's LAN address, for example `ws://192.168.1.20:7880`. A browser on this PC uses `http://localhost:9080`, not `10.0.2.2`.

For video on a phone, set `rtc.node_ip` in `infra/livekit/livekit.yaml` to that same LAN address and restart LiveKit. The teacher publishes camera and microphone. Students subscribe.

## Email

Leave `MAIL_HOST` empty to log welcome, payment, announcement, class, and quiz messages instead of sending them. To send real mail, set `MAIL_HOST`, `MAIL_PORT`, `MAIL_USERNAME`, `MAIL_PASSWORD`, and `MAIL_FROM`.

## Flutter coaching app

The coaching app is `flutter_coaching_management`. Do not run `flutter run` from the repository root, and do not use `flutter_app` for coaching. `flutter_app` is the combined app; `flutter_school_management` is the school app.

Install Flutter 3.38 or newer (this project was built with 3.47), Xcode on a Mac, and CocoaPods. The API gateway is `http://localhost:9080` when Docker is running on the same computer. A phone or another laptop must use this PC's address, currently `http://10.10.21.228:9080`. Both computers must be on the same Wi-Fi.

Web:

```bash
cd flutter_coaching_management
flutter pub get
flutter run -d web-server --web-hostname localhost --web-port 7360
```

iOS Simulator on a Mac:

```bash
cd flutter_coaching_management
flutter clean
flutter pub get
cd ios
pod install
cd ..
open -a Simulator
flutter run -d ios
```

Student login uses the saved API address, which defaults to `http://localhost:9080`. When the backend is on the Windows PC, open **Admin or Teacher login**, set Server address to `http://10.10.21.228:9080`, then return to student login. After sign-in, the same address can also be changed in Settings.

### Android emulator keyboard (laptop typing)

If the **Fairyland** emulator ignores your PC keyboard, the AVD may have hardware keyboard disabled. From the repo root:

```powershell
.\scripts\enable-fairyland-emulator-keyboard.ps1
flutter emulators --launch Fairyland
```

Then tap a text field in the app and type. Click the emulator window first so focus is not in the IDE. You can also use the on-screen keyboard: emulator **⋯ → Settings → General → Show virtual keyboard**.

On the login screen, a browser uses `http://localhost:9080`. The Android emulator uses `http://10.0.2.2:9080`. A phone on the same Wi-Fi should use `http://<this-pc-lan-ip>:9080`.

Sign in as the Super Admin, create an Admin or Teacher and a Student, publish a course with a start and end time, add a subject folder, assign the teacher, then buy the course from the student account.

Downloaded recordings are stored on the device and listed on the Downloads tab. Playback works without the network after the file is saved. The server still refuses a new download outside the course window.
