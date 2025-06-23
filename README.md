# 🏥 Patient Consent Ledger

A blockchain-based smart contract for managing patient consent for health data access. Built with Clarity for the Stacks blockchain.

## 📋 Overview

The Patient Consent Ledger enables patients to grant, manage, and revoke consent for healthcare providers to access their medical data. All consent records are stored immutably on-chain with expiration dates and granular permissions.

## ✨ Features

- 👤 **Patient Registration**: Patients can register with personal information
- 🏥 **Healthcare Provider Registration**: Medical providers can register and get verified
- ✅ **Consent Management**: Grant consent with specific scope, purpose, and expiration
- ❌ **Consent Revocation**: Patients can revoke consent at any time
- 🔍 **Consent Verification**: Check if consent is valid and active
- ⏰ **Automatic Expiration**: Consents automatically expire after specified blocks
- 📊 **Data Access Control**: Granular control over what data types can be accessed

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet new patient-consent-project
cd patient-consent-project
```

Copy the contract code into `contracts/Patient-Consent-Ledger.clar`

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## 📖 Usage

### For Patients

#### 1. Register as a Patient
```clarity
(contract-call? .Patient-Consent-Ledger register-patient "John Doe" "john@email.com" "+1234567890")
```

#### 2. Grant Consent to a Healthcare Provider
```clarity
(contract-call? .Patient-Consent-Ledger grant-consent 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  "Access to medical records for treatment" 
  u1000 
  "Routine checkup and diagnosis"
  (list "blood-test" "x-ray" "medical-history"))
```

#### 3. Revoke Consent
```clarity
(contract-call? .Patient-Consent-Ledger revoke-consent 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u1)
```

### For Healthcare Providers

#### 1. Register as a Healthcare Provider
```clarity
(contract-call? .Patient-Consent-Ledger register-healthcare-provider 
  "City General Hospital" 
  "LIC123456" 
  "General Medicine")
```

#### 2. Check Consent Validity
```clarity
(contract-call? .Patient-Consent-Ledger check-consent-validity 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  'SP3X6QWWETNP6RJEAXHQFXPJF0W6CQNVS1JHKQHQX 
  u1)
```

### For Contract Owner

#### Verify Healthcare Provider
```clarity
(contract-call? .Patient-Consent-Ledger verify-provider 
  'SP3X6QWWETNP6RJEAXHQFXPJF0W6CQNVS1JHKQHQX)
```

## 🔧 Functions

### Public Functions

| Function | Description |
|----------|-------------|
| `register-patient` | Register a new patient |
| `register-healthcare-provider` | Register a healthcare provider |
| `verify-provider` | Verify a healthcare provider (owner only) |
| `grant-consent` | Grant consent to a provider |
| `revoke-consent` | Revoke previously granted consent |
| `update-patient-info` | Update patient information |
| `deactivate-patient` | Deactivate patient account |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `check-consent-validity` | Check if consent is valid and active |
| `get-patient-info` | Get patient information |
| `get-provider-info` | Get provider information |
| `get-consent-details` | Get detailed consent information |
| `can-access-data` | Check if provider can access patient data |
| `get-contract-stats` | Get contract statistics |

## 🛡️ Security Features

- ✅ Only patients can grant/revoke their own consent
- ✅ Automatic consent expiration
- ✅ Provider verification system
- ✅ Immutable consent history
- ✅ Granular data type permissions

## 📊 Error Codes

| Code | Description |
|------|-------------|
| u100 | Unauthorized access |
| u101 | Patient not found |
| u102 | Provider not found |
| u103 | Consent not found |
| u104 | Invalid expiry date |
| u105 | Consent expired |
| u106 | Already exists |
| u107 | Invalid scope |

## 🤝
