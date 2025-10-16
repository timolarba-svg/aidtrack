
## Overview

AidTrack is a blockchain-based emergency relief aid tracking system built on the Stacks blockchain that ensures transparent delivery of humanitarian assistance. The platform provides end-to-end visibility of relief operations, from donation collection to final distribution to beneficiaries.

## Core Features

### 🚨 Emergency Response Management
- **Crisis Registration**: Document and track emergency situations
- **Resource Requirements**: Define needed aid types and quantities
- **Urgency Classification**: Prioritize aid distribution based on severity
- **Geographic Tracking**: Monitor aid delivery across affected areas

### 📦 Aid Distribution Tracking
- **Supply Chain Visibility**: Track aid packages from donors to recipients
- **Real-time Status Updates**: Monitor aid shipment progress
- **Delivery Confirmation**: Verify successful aid distribution
- **Impact Measurement**: Record and analyze aid effectiveness

## Smart Contracts

### 1. Aid Registry (`aid-registry.clar`)
- Manages emergency crisis registration and tracking
- Handles aid package creation and categorization
- Controls donor registration and verification
- Tracks aid requirements and fulfillment status

### 2. Distribution Tracker (`distribution-tracker.clar`)
- Monitors aid shipment and delivery status
- Manages distribution points and beneficiaries
- Handles delivery confirmation and verification
- Processes distribution reports and analytics

## Key Functions

- `register-emergency`: Document new emergency situations
- `create-aid-package`: Register aid donations and supplies
- `track-shipment`: Monitor aid package movement
- `confirm-delivery`: Verify aid reached beneficiaries
- `update-distribution`: Record distribution progress
- `generate-report`: Create transparency reports

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts
- Stacks wallet for interaction

### Installation
```bash
git clone <repository-url>
cd aidtrack
clarinet check
clarinet test
```

## Usage Examples

### Register Emergency Situation
```clarity
(contract-call? .aid-registry register-emergency 
  "Hurricane Relief - Florida 2024"
  "Category 4 hurricane affecting 500K residents"
  u4  ;; High priority
  "florida-southeast")
```

### Create Aid Package
```clarity
(contract-call? .aid-registry create-aid-package 
  u1  ;; emergency ID
  "Medical Supplies"
  u1000  ;; quantity
  'ST1DONOR123...)  ;; donor address
```

### Track Aid Distribution
```clarity
(contract-call? .distribution-tracker track-shipment 
  u1  ;; package ID
  "in-transit"
  "Miami Distribution Center")
```

## Aid Categories

### 🏥 Medical Supplies
- Emergency medical equipment
- Medications and pharmaceuticals
- First aid supplies
- Hospital equipment

### 🍞 Food & Water
- Emergency food rations
- Clean water supplies
- Baby formula and supplies
- Nutritional supplements

### 🏠 Shelter & Clothing
- Emergency shelters
- Blankets and bedding
- Clothing and footwear
- Temporary housing materials

### ⚡ Infrastructure Support
- Generators and fuel
- Communication equipment
- Transportation resources
- Repair equipment

## License

This project is licensed under the MIT License.

## Disclaimer

This is experimental software for emergency relief coordination. Always verify aid delivery through multiple channels and official relief organizations.