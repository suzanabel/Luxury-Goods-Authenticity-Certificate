# Luxury Goods Authenticity Certificate Smart Contract

## Overview

A comprehensive Clarity smart contract for managing luxury goods authentication certificates on the Stacks blockchain. This contract provides a complete system for creating, verifying, transferring, and tracking luxury items with immutable proof of authenticity and ownership history.

## Features

### 🔐 Core Functionality

- **Certificate Creation** - Verified manufacturers can issue digital certificates for luxury goods
- **Ownership Transfer** - Secure transfer of certificates with complete price and ownership tracking
- **Authenticity Verification** - Multi-level verification system with scoring (0-100)
- **Counterfeit Reporting** - Community-driven reporting system for suspicious items
- **Ownership History** - Complete provenance tracking (up to 50 transfers per item)

### 👥 Role Management

- **Contract Owner** - Administrative control over manufacturer verification
- **Manufacturers** - Authorized entities that can create certificates
- **Owners** - Current certificate holders with transfer rights
- **Public** - Anyone can view certificates and report counterfeits

## Contract Structure

### Data Maps

1. **manufacturers** - Registry of verified manufacturer principals
2. **certificates** - Core certificate data (brand, model, serial number, etc.)
3. **ownership-history** - Complete transfer history with timestamps and prices
4. **owner-certificates** - Index of certificates by owner (up to 100 per owner)
5. **certificate-authenticity** - Detailed authentication records with scores

### Key Functions

#### Administrative Functions

**`add-manufacturer`**
```clarity
(add-manufacturer (manufacturer principal))
```
- **Access**: Contract owner only
- **Purpose**: Add a verified manufacturer to the registry
- **Validation**: Prevents adding self or contract owner

**`remove-manufacturer`**
```clarity
(remove-manufacturer (manufacturer principal))
```
- **Access**: Contract owner only
- **Purpose**: Remove manufacturer from verified registry

#### Certificate Management

**`create-certificate`**
```clarity
(create-certificate 
  (item-id (string-ascii 64))
  (brand (string-ascii 50))
  (model (string-ascii 100))
  (serial-number (string-ascii 100))
  (manufacture-date uint)
  (price uint)
  (metadata-uri (optional (string-ascii 256)))
)
```
- **Access**: Verified manufacturers only
- **Returns**: Certificate ID (uint)
- **Validations**:
  - All string fields must be non-empty
  - Price must be greater than 0
  - Manufacture date cannot be in the future
  - Metadata URI (if provided) must be valid

**`transfer-certificate`**
```clarity
(transfer-certificate (cert-id uint) (new-owner principal) (sale-price uint))
```
- **Access**: Current certificate owner only
- **Purpose**: Transfer ownership with price tracking
- **Validations**:
  - Certificate must exist and be verified
  - Cannot transfer to self or contract owner
  - Price must be greater than 0

**`verify-authenticity`**
```clarity
(verify-authenticity 
  (cert-id uint)
  (authenticity-score uint)
  (notes (string-ascii 256))
)
```
- **Access**: Contract owner or verified manufacturers
- **Purpose**: Perform authenticity verification with scoring
- **Validations**:
  - Score must be between 0-100
  - Notes must be non-empty
  - Certificates with score ≥70 are marked as verified

**`update-metadata`**
```clarity
(update-metadata (cert-id uint) (new-metadata-uri (string-ascii 256)))
```
- **Access**: Current certificate owner only
- **Purpose**: Update IPFS/metadata URI for certificate

**`report-counterfeit`**
```clarity
(report-counterfeit (cert-id uint) (report-notes (string-ascii 256)))
```
- **Access**: Anyone
- **Purpose**: Report suspected counterfeit items
- **Effect**: Sets authenticity score to 0 and marks as unverified

#### Read-Only Functions

- **`get-certificate`** - Retrieve certificate details
- **`get-ownership-history`** - View complete transfer history
- **`get-authenticity-info`** - Get verification details
- **`is-verified-manufacturer`** - Check if principal is verified manufacturer
- **`get-owner-certificates`** - List all certificates owned by a principal
- **`get-certificate-count`** - Get total number of certificates issued
- **`get-full-certificate-info`** - Get comprehensive certificate data

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Function restricted to contract owner |
| u101 | `err-not-found` | Certificate does not exist |
| u102 | `err-unauthorized` | Caller not authorized for action |
| u103 | `err-already-exists` | Resource already exists |
| u104 | `err-invalid-manufacturer` | Caller is not a verified manufacturer |
| u105 | `err-already-transferred` | Certificate already transferred |
| u106 | `err-not-verified` | Certificate not verified for transfer |
| u107 | `err-invalid-price` | Price must be greater than 0 |
| u108 | `err-invalid-score` | Authenticity score must be 0-100 |
| u109 | `err-invalid-input` | General input validation failure |

## Security Features

### Input Validation
- All string inputs checked for non-zero length
- Certificate IDs validated against current nonce
- Principals validated to prevent self-referencing
- Optional metadata properly validated using pattern matching
- Price and score range validation

### Access Control
- Role-based permissions (owner, manufacturer, certificate holder)
- Principal validation prevents unauthorized actions
- Certificate existence checks before operations

### Data Integrity
- Immutable ownership history
- Timestamped transactions using block height
- Cannot transfer unverified certificates
- Complete audit trail for all verifications

## Usage Example

### 1. Setup (Contract Owner)
```clarity
;; Add a verified manufacturer
(contract-call? .luxury-auth add-manufacturer 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### 2. Create Certificate (Manufacturer)
```clarity
;; Issue a certificate for a Rolex watch
(contract-call? .luxury-auth create-certificate 
  "ROLEX-SUB-2024-001"
  "Rolex"
  "Submariner Date 126610LN"
  "SN123456789"
  u144000  ;; block height
  u15000000000  ;; 15,000 STX in micro-STX
  (some "ipfs://QmXyz...abc123")
)
;; Returns: (ok u1)
```

### 3. Verify Authenticity
```clarity
;; Verify the certificate
(contract-call? .luxury-auth verify-authenticity 
  u1
  u95
  "Authenticated by authorized dealer. All serial numbers verified."
)
```

### 4. Transfer Ownership
```clarity
;; Transfer to new owner
(contract-call? .luxury-auth transfer-certificate 
  u1
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
  u16000000000  ;; 16,000 STX
)
```

### 5. Query Certificate
```clarity
;; Get full certificate information
(contract-call? .luxury-auth get-full-certificate-info u1)
```

## Limitations

- Maximum 50 ownership transfers per certificate
- Maximum 100 certificates per owner index
- String length limits (brand: 50, model: 100, serial: 100, notes: 256)
- Metadata URI limited to 256 characters

## Best Practices

1. **For Manufacturers**:
   - Use unique, descriptive item IDs
   - Include comprehensive metadata URIs (IPFS recommended)
   - Set accurate manufacture dates
   - Price items appropriately in micro-STX

2. **For Buyers**:
   - Always verify certificate authenticity before purchase
   - Check ownership history for suspicious patterns
   - Verify manufacturer is in the authorized registry
   - Review authenticity scores and verification notes

3. **For Administrators**:
   - Carefully vet manufacturers before authorization
   - Monitor for suspicious counterfeit reports
   - Maintain up-to-date manufacturer registry
