import { TextField } from '@mui/material';

interface SaleSupplierGainFieldProps {
  supplierId: string;
  supplierName?: string;
  value: string;
  onChange: (value: string) => void;
  disabled?: boolean;
}

export function SaleSupplierGainField({ supplierId, supplierName, value, onChange, disabled }: SaleSupplierGainFieldProps) {
  if (!supplierId) return null;

  return (
    <TextField
      label={`% de ganho da lojinha (${supplierName || 'fornecedor'})`}
      type="number"
      value={value}
      onChange={(event) => onChange(event.target.value)}
      inputProps={{ min: 0, max: 100, step: 0.01 }}
      helperText="Opcional. Se ficar 0, a venda não gera ganho para a lojinha nesse item."
      fullWidth
      disabled={disabled}
    />
  );
}
