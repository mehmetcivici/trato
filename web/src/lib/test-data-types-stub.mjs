// Test koşucusu için data/types.ts yerine geçer: DataError'ın parametre özelliği (public code) Node'un tür soyma
// kipinde çalışmaz. Gerçek sınıfla aynı şekil (code, details, name, message = code).
export class DataError extends Error {
  constructor(code, details) {
    super(code);
    this.code = code;
    this.details = details;
    this.name = "DataError";
  }
}
