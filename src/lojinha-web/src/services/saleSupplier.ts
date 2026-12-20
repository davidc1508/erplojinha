export interface SaleSupplierOption {
  id: string;
  name: string;
}

export function findSaleSupplier(options: SaleSupplierOption[], id: string) {
  return options.find((option) => option.id.toLowerCase() === id.toLowerCase());
}

// A API usa o fornecedor do produto quando o item não informa um fornecedor.
export function resolveSaleSupplierId(
  selectedSupplierId: string | null | undefined,
  productSupplierId: string | null | undefined,
  options: SaleSupplierOption[] = []
): string {
  const supplierId = selectedSupplierId || productSupplierId || '';
  return supplierId ? findSaleSupplier(options, supplierId)?.id ?? supplierId : '';
}
