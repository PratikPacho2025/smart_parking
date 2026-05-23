# 🚗 IoT-Based Smart Parking System

## 📌 Overview

The **IoT-Based Smart Parking System** is a prototype solution designed to efficiently manage parking spaces using sensors and real-time data. It helps users identify available parking slots, reserve them, and improves overall parking management.

This system integrates **IoT, Mobile App, and Machine Learning (conceptual)** to provide a smart and scalable parking solution.

---

## 🎯 Key Features

* 📡 **Real-Time Slot Detection**
  Ultrasonic sensors detect whether a parking slot is free or occupied.

* 📱 **Live Dashboard (Flutter App)**
  Displays parking slot status with a clean UI and dark mode support.

* 📅 **Slot Reservation**
  Users can reserve available parking slots.

* 🚪 **Automatic Gate Control**
  Servo motor opens/closes gate based on availability.

* 🔍 **License Plate Recognition**
  Detects vehicle number using Python, OpenCV, and OCR.

* 🤖 **Parking Prediction (Prototype)**
  Predicts future parking occupancy using machine learning.

---

## 🧠 System Architecture

```
Ultrasonic Sensors
        ↓
Arduino Uno
        ↓
ESP8266 WiFi Module
        ↓
Cloud (Firebase - Planned)
        ↓
Flutter Mobile App
```

### Additional Modules:

* Camera → License Plate Recognition
* ML Model → Parking Prediction
* Servo Motor → Gate Control

---

## 🧰 Hardware Components

* Arduino Uno
* Ultrasonic Sensors (HC-SR04)
* ESP8266 WiFi Module
* Servo Motor (SG90)
* Camera / Webcam
* LED Indicators
* Breadboard & Jumper Wires
* Power Supply

---

## 💻 Tech Stack

### Embedded System

* Arduino IDE
* C / C++

### Mobile Application

* Flutter
* Dart

### Backend / Cloud

* Firebase (Future Integration)

### Computer Vision

* Python
* OpenCV
* Tesseract OCR

### Machine Learning

* Python
* Pandas
* Scikit-learn

---

## 📊 Dataset & Machine Learning

* Dataset contains:

  * Timestamp (`created_at`)
  * Occupancy (`field2` → 0 = free, 1 = occupied)

* Data Processing:

  * Extract hour and day from timestamp
  * Convert into structured format

```
hour | day | occupied
```

* Model:

  * Linear Regression


## 🚀 How It Works

1. Sensors detect parking slot availability
2. Arduino processes sensor data
3. Data is sent to the cloud (planned)
4. App displays real-time slot status
5. Users can reserve slots
6. Gate opens automatically if parking is available
7. ML predicts future occupancy

---

## 📱 UI Highlights

* Dashboard with total, available, occupied slots
* Parking grid with color indicators
* Dark mode support
* Real-time UI updates

