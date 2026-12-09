-- Add pickup and delivery proof image columns to orders
ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS pickup_proof_image VARCHAR(255) NULL AFTER delivered_at,
  ADD COLUMN IF NOT EXISTS delivery_proof_image VARCHAR(255) NULL AFTER pickup_proof_image;
