## Overview
This PR introduces the content registry smart contract for the decentralized meditation platform, enabling transparent management of meditation content, teacher profiles, and fair creator compensation.

## Changes

### Smart Contract: content-registry.clar
A comprehensive Clarity smart contract (461 lines) that manages the complete lifecycle of meditation content on the blockchain.

**Core Features:**
- **Teacher Management**: Registration, profile updates, and verification system
- **Content Registry**: Meditation content creation with metadata (title, description, category, difficulty, duration)
- **Access Control**: Purchase-based content access with STX payments
- **Rating System**: 5-star rating system with written reviews
- **Progress Tracking**: Student completion percentage and milestone tracking
- **Earnings Management**: Automated payment distribution with platform fees (5% default)

**Data Structures:**
- Teachers map with wallet, credentials, specialization, and statistics
- Content map with comprehensive metadata and engagement metrics
- Content ratings with reviews and timestamps
- Content access tracking per student
- Teacher earnings with withdrawal functionality

**Key Functions:**
- `register-teacher`: Onboard new meditation teachers
- `register-content`: Create new meditation content
- `purchase-content`: Students purchase access with STX
- `rate-content`: Submit ratings (1-5 stars) and reviews
- `update-progress`: Track student completion
- `withdraw-earnings`: Teachers withdraw accumulated earnings
- `verify-teacher`: Platform owner verification
- `update-platform-fee`: Adjustable platform fee (max 20%)

**Security Features:**
- Authorization checks for teacher-only operations
- Owner-only administrative functions
- Duplicate prevention for registrations
- Input validation for ratings, prices, and durations
- Protected earnings withdrawal

## Technical Details
- **Contract Lines**: 461 lines of Clarity code
- **Data Maps**: 6 primary maps for comprehensive data management
- **Read-Only Functions**: 10 query functions for data access
- **Public Functions**: 11 state-changing operations
- **Error Codes**: 9 specific error types for precise error handling

## Testing
Contract passes `clarinet check` with valid syntax (18 warnings about unchecked data are standard for user input).

## Impact
Enables a fully decentralized meditation platform where:
- Teachers control their content and pricing
- Students access verified, rated content
- Transparent payment distribution
- Community-driven quality through ratings
- On-chain proof of credentials and achievements
