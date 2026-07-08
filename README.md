# 🚗 IoT-Based Smart Parking System

An IoT-based Smart Parking System that monitors parking slot occupancy in real time using ESP32 and sensors. The system uses **Firebase Realtime Database** as the intermediary between the hardware and the Flutter application, allowing users to view live parking availability. A Machine Learning model is used to predict future parking occupancy based on historical parking data.

---

# 📌 Project Overview

The Smart Parking System helps drivers quickly identify available parking spaces, reducing traffic congestion, fuel consumption, and the time spent searching for parking.

The ESP32 collects data from parking sensors and uploads it to Firebase Realtime Database. The Flutter application reads the data directly from Firebase and displays the live status of each parking slot. Historical parking data is used by a Machine Learning model to predict future occupancy.

---

# ✨ Features

- Real-time parking slot monitoring
- Live parking updates using Firebase Realtime Database
- ESP32-based IoT hardware
- Machine Learning parking prediction
- Flutter mobile application
- User authentication
- Parking history
- Real-time dashboard
- Automatic slot status updates

---

# 🏗 System Architecture

```
Ultrasonic Sensor
        │
        ▼
      ESP32
        │
        ▼
Firebase Realtime Database
        │
 ┌──────┴─────────┐
 ▼                ▼
Flutter App   ML Prediction
```

---

# 🛠 Tech Stack

## Hardware

- ESP32
- HC-SR04 Ultrasonic Sensor
- IR Sensor
- Servo Motor
- LCD Display (Optional)
- Breadboard
- Jumper Wires

---

## Software

- Flutter
- Dart
- Firebase Realtime Database
- Firebase Authentication
- Python
- Flask
- Arduino IDE
- VS Code

---

# 📂 Project Structure

```
Smart-Parking-System/

│
├── flutter_app/
│
├── esp32/
│
├── ml_model/
│
├── backend/
│
├── dataset/
│
└── README.md
```

---

# ⚙ Working Flow

1. The ultrasonic sensor detects whether a parking slot is occupied.
2. ESP32 reads the sensor values.
3. ESP32 uploads the parking status to Firebase Realtime Database.
4. Firebase stores the latest parking information.
5. The Flutter application listens for changes in Firebase and updates the UI instantly.
6. Historical parking data is processed by the Machine Learning model to predict future parking availability.

---

# 🔥 Firebase Services Used

- Firebase Realtime Database
- Firebase Authentication

---

# 🤖 Machine Learning

The Machine Learning model predicts future parking occupancy using historical parking data.

### Features Used

- Hour of the day
- Day of the week
- Weekend indicator
- Slot ID
- Occupancy status

### Algorithms

- Random Forest
- Decision Tree
- Logistic Regression

---

# 📱 Flutter Application

### Screens

- Login
- Register
- Home Dashboard
- Live Parking Slots
- Parking Prediction
- User Profile

---

# 🚀 Installation

## Clone Repository

```bash
git clone https://github.com/yourusername/Smart-Parking-System.git
```

### Flutter

```bash
flutter pub get
flutter run
```

### ESP32

1. Install ESP32 Board in Arduino IDE.
2. Install the required libraries.
3. Configure your Wi-Fi credentials.
4. Add your Firebase credentials.
5. Upload the code to the ESP32.

### Machine Learning

```bash
pip install -r requirements.txt
python train.py
```

---

# 📈 Future Improvements

- QR Code-based parking
- Google Maps integration
- AI-based parking recommendations
- Multi-floor parking support
- Admin dashboard
- Camera-based vehicle detection
- Push notifications

---

# 🎯 Applications

- Shopping malls
- Hospitals
- Colleges
- Office buildings
- Residential societies
- Smart cities

---

# 👨‍💻 Team

- Pratik Balasaheb Pachorkar
- Team Members

---

# 📄 License

This project was developed for educational purposes as part of a B.Tech Computer Engineering project.

---

# 🙏 Acknowledgements

We thank our project guide, faculty members, and teammates for their support and guidance throughout the development of this project.
