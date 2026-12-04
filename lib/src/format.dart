import 'package:intl/intl.dart';

final _guMoney = NumberFormat.currency(locale: 'gu_IN', symbol: '₹', decimalDigits: 2);
final _guNumber = NumberFormat.decimalPattern('gu_IN');
final _guDate = DateFormat('dd-MM-yyyy', 'gu_IN');

String moneyFromPaise(int paise) => _guMoney.format(paise / 100);
String moneyFromRupees(num rupees) => _guMoney.format(rupees);
String guNumber(num value) => _guNumber.format(value);
String guDate(DateTime value) => _guDate.format(value);
int rupeesToPaise(String value) {
  final normalized = value.trim().replaceAll(',', '').replaceAll('₹', '');
  final amount = double.tryParse(normalized);
  if (amount == null || amount < 0) throw const FormatException('રકમ યોગ્ય નથી');
  return (amount * 100).round();
}
