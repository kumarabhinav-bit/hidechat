# 📱 Product Requirements Document (PRD)
## App Name: Hide Chat

---

## 1. 📌 Overview

Hide Chat is a privacy-focused messaging application built using Flutter and Supabase.  
It enables users to communicate securely using a unique token-based connection system instead of phone numbers or public usernames.

---

## 2. 🎯 Product Goals

- Provide private and secure communication
- Eliminate dependency on phone numbers
- Enable fast and simple user connections
- Deliver real-time chat with media sharing
- Maintain a clean, familiar messaging UI

---

## 3. 👤 Target Users

- Privacy-conscious users
- Users who prefer anonymous communication
- Students and small groups
- Users avoiding phone-number-based apps

---

## 4. 🧩 Key Features

### 4.1 Authentication
- Google (Gmail) login via Supabase
- Automatic account creation for new users
- Persistent login sessions

### 4.2 Token-Based Connection
- Unique token generated per user
- Users connect by sharing tokens
- No public search or discovery

### 4.3 Real-Time Chat
- One-to-one messaging
- Instant message delivery using Supabase Realtime
- Message timestamps

### 4.4 Image Sharing
- Upload images via Supabase Storage
- Send and receive images in chat

### 4.5 Join Now Feature
- Quick connection via token input
- Popup-based UI interaction

---

## 5. 🛠️ Tech Stack

### Frontend
- Flutter (Dart)

### Backend (Supabase)
- Authentication (Google OAuth)
- PostgreSQL Database
- Realtime subscriptions
- Storage (image uploads)

---

## 6. 🔐 Functional Requirements

### 6.1 User Authentication
- User can log in via Google
- System creates user profile if not exists
- System assigns unique token

### 6.2 Token System
- Each user has a unique token
- Token must be shareable
- Token must be validated before connection

### 6.3 Connection System
- Users can connect using token
- System stores connection in database
- Duplicate connections should be prevented

### 6.4 Messaging System
- Send text messages
- Send images
- Fetch chat history
- Real-time updates

### 6.5 Join Now Flow
- User clicks "Join Now"
- Popup appears
- User enters token
- System validates token
- Connection established
- Chat screen opens

---

## 7. 🧾 Database Schema

### Users Table
| Field | Type | Description |
|------|------|------------|
| id | UUID | Primary key |
| email | TEXT | User email |
| username | TEXT | Optional |
| token | TEXT | Unique code |
| created_at | TIMESTAMP | Created time |

---

### Connections Table
| Field | Type |
|------|------|
| id | UUID |
| user1_id | UUID |
| user2_id | UUID |
| created_at | TIMESTAMP |

---

### Messages Table
| Field | Type |
|------|------|
| id | UUID |
| sender_id | UUID |
| receiver_id | UUID |
| message | TEXT |
| image_url | TEXT |
| created_at | TIMESTAMP |

---

## 8. 📲 User Flow

### 8.1 Onboarding
1. Open app
2. Click "Continue with Gmail"
3. Account created / logged in
4. Token generated

---

### 8.2 Connecting Users
1. User A shares token
2. User B logs in
3. User B clicks "Join Now"
4. Enters token
5. Connection established

---

### 8.3 Chat Flow
1. Open chat screen
2. Send message/image
3. Real-time update to receiver

---

## 9. 🎨 UI Requirements

- WhatsApp-like interface
- Bottom navigation bar:
  - Chats
  - Settings
  - Join Now (center/highlighted)
- Chat bubbles (sender/receiver)
- Image preview support
- Popup modal for token entry

---

## 10. ⚡ Non-Functional Requirements

### Performance
- Messages should deliver in real-time (<1 second delay)

### Scalability
- Should support thousands of concurrent users

### Security
- Secure authentication via Google OAuth
- Token validation required
- No public exposure of user data

### Reliability
- Data consistency in chats
- Retry mechanism for failed messages (future)

---

## 11. 🔒 Privacy Requirements

- No phone number required
- No public user search
- Token-based private connections
- Minimal personal data storage

---

## 12. 🚀 Future Enhancements

- Typing indicators
- Online/offline status
- Voice messages
- End-to-end encryption
- Group chats (multi-token system)
- Push notifications

---

## 13. 📊 Success Metrics

- Number of active users
- Number of successful connections via token
- Message delivery success rate
- User retention rate
- Daily active users (DAU)

---

## 14. ⚠️ Risks & Challenges

- Token misuse or spam
- Real-time sync reliability
- Image storage costs
- Scaling Supabase infrastructure

---

## 15. ✅ Summary

Hide Chat is a lightweight, privacy-first messaging app that replaces traditional contact-based systems with a secure token-based connection model. It focuses on simplicity, anonymity, and real-time communication.

---