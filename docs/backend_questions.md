# Backend Questions

## Order Placement Payload (`POST /checkout`)
- **Question:** Does the server ignore client-provided `price` fields in the order items payload during checkout, or does it recompute prices from its own catalog?
- **Action Required:** Backend owner must confirm that client-sent item prices are ignored and prices are recomputed server-side for security and integrity.
