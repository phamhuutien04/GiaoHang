const money = value => Math.round(Number(value) || 0);

function packageFees(service, weight, dimensions, defaults = {}) {
  const divisor = Number(service.volume_divisor ?? defaults.volumeDivisor ?? 0);
  const includedWeight = Number(service.included_weight_kg ?? defaults.includedWeightKg ?? 0);
  const feePerKg = Number(service.fee_per_kg ?? defaults.feePerKg ?? 0);
  const chargeableWeight = dimensions.length && divisor > 0
    ? Math.max(weight, dimensions.reduce((volume, side) => volume * side, 1) / divisor)
    : weight;
  const baseFee = money(service.base_fee);
  const weightFee = money(Math.max(0, chargeableWeight - includedWeight) * feePerKg);
  const serviceSurcharge = money(service.service_surcharge);
  const bulkySurcharge = dimensions.length && service.max_dimension_cm &&
    Math.max(...dimensions) > Number(service.max_dimension_cm) ? money(service.bulky_surcharge) : 0;
  return { chargeableWeight, baseFee, weightFee, serviceSurcharge, bulkySurcharge };
}

module.exports = { packageFees };
