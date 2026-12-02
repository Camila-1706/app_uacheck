class ImportedStudent {
  final String code;
  final String name;
  final String email; // MAIL_INST del archivo; vacío si no venía

  const ImportedStudent({
    required this.code,
    required this.name,
    this.email = '',
  });
}
