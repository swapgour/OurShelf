import 'package:flutter_test/flutter_test.dart';
import 'package:ourshelf/src/data/receipt_parser.dart';

void main() {
  test('parses a Qty/MRP/Rate/Amt two-line thermal-receipt layout', () {
    final lines = [
      '26/2,Doddabanahalli Main Road Blr-49',
      'Bidare Agrahara Bengaluru-560049',
      'PH:9513336999,9164448111',
      'Order Through Whatsapp : 8150002444',
      'GST No:29AAIFF7936N2ZK',
      'SALES BILL',
      'Bill No : 85706',
      'Date : 04/12/26',
      'User : Majid',
      'Time : 08:16 AM',
      'Name: SWAPNIL GO',
      'Item Name',
      'Qty',
      'MRP',
      'Rate',
      'Amt',
      'CASHEW-W240',
      '0.210 1720.0 1375.0 288.75',
      'KELLOGGS MILLET MUESLI FRUIT AND SEEDS',
      '1.000 140.00 170.00 170.00',
      'GOOD NIGHT FAST CARD',
      '2.000 10.00 10.00 20.00',
      'NANDINI GHEE POUCH 500G',
      '1.000 425.00 415.00 415.00',
      'HOMELITES RS2',
      '1.000 10.00 9.00 9.00',
      'VIM NEW LEMON 480ML',
      '1.000 69.00 65.00 65.00',
      'RICE BASMATHI LOOSE',
      '5.020 125.00 105.00 527.10',
      'LUVLAP DIAPER PANTS XXL',
      '2.000 499.00 249.50 499.00',
      'CUBE',
      '1.000 180.00 130.00 130.00',
      'Tot Qty : 29.97',
      'Tot Items : 21.00',
      'MRP TOTAL 6016.045',
      'DISCOUNT 1300.54',
      'NET AMOUNT : 4746',
      'You Have Saved: 1300.54',
    ];

    final parsed = parseReceiptLines(lines);
    final byName = {for (final p in parsed) p.name.toLowerCase(): p};

    expect(byName['cashew-w240']?.quantity, '0.21');
    expect(byName['cashew-w240']?.price, 288.75);

    expect(byName['kelloggs millet muesli fruit and seeds']?.quantity, '1');
    expect(byName['kelloggs millet muesli fruit and seeds']?.price, 170.00);

    expect(byName['good night fast card']?.quantity, '2');
    expect(byName['good night fast card']?.price, 20.00);

    expect(byName['homelites rs2']?.quantity, '1');
    expect(byName['homelites rs2']?.price, 9.00);

    expect(byName['rice basmathi loose']?.quantity, '5.02');
    expect(byName['rice basmathi loose']?.price, 527.10);

    expect(byName['luvlap diaper pants xxl']?.quantity, '2');
    expect(byName['luvlap diaper pants xxl']?.price, 499.00);

    // Boilerplate must never surface as items.
    for (final noisy in [
      'sales bill', 'bill no', 'date', 'user',
      'time', 'name', 'item name', 'qty', 'mrp', 'rate', 'amt',
      'tot qty', 'tot items', 'mrp total', 'discount', 'net amount',
      'you have saved',
    ]) {
      expect(byName.containsKey(noisy), isFalse, reason: '"$noisy" leaked through as an item');
    }

    expect(parsed.length, 9);
  });

  test('parses a classic single-line Sl/Description/Qty/Rate/Amount bill', () {
    final lines = [
      'Freshly Grow',
      'Doddabanahalli, Kannamangala Post',
      'Bidarahalli Hobali, Bengaluru - 560067',
      'State Name : Karnataka, Code : 29',
      'Mob :+91 9980025433',
      'Tax Invoice',
      'Bill No : 95794',
      'Time : 19:46 hrs',
      'Date : 3-11-2026',
      'User : a',
      'SI Description HSN/SAC Qty Rate Amount',
      '1 Rice 2.00 110.00 220.00',
      '2 Atta 10.00 40.00 400.00',
      '3 Ghee 1 160.00 160.00',
      '4 Curd 2 34.00 68.00',
      '5 Groundnut 1.00 175.00 175.00',
      '1023.00',
      'Total ₹ 1023.00',
      'Cash : 1023.00',
      'Total Paid 1023.00',
      'Thank you Visit Again',
    ];

    final parsed = parseReceiptLines(lines);
    final byName = {for (final p in parsed) p.name.toLowerCase(): p};

    expect(byName['rice']?.quantity, '2');
    expect(byName['rice']?.price, 220.00);

    expect(byName['atta']?.quantity, '10');
    expect(byName['atta']?.price, 400.00);

    expect(byName['ghee']?.quantity, '1');
    expect(byName['ghee']?.price, 160.00);

    expect(byName['curd']?.quantity, '2');
    expect(byName['curd']?.price, 68.00);

    expect(byName['groundnut']?.quantity, '1');
    expect(byName['groundnut']?.price, 175.00);

    for (final noisy in [
      'bill no', 'date', 'user', 'time', 'tax invoice', 'total',
      'cash', 'total paid',
    ]) {
      expect(byName.containsKey(noisy), isFalse, reason: '"$noisy" leaked through as an item');
    }
  });
}
