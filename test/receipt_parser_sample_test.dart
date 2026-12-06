import 'package:flutter_test/flutter_test.dart';
import 'package:ourshelf/src/data/receipt_parser.dart';

void main() {
  test('parses the full 23-item Qty/MRP/Rate/Amt two-line thermal-receipt layout', () {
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
      '1.000 340.00 170.00 170.00',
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
      'HARPIC REFRESHING MARINE 500ML',
      '1.000 120.00 115.00 115.00',
      'FREEDOM SF OIL 1LTR',
      '1.000 210.00 195.00 195.00',
      'NYLON ROPE 30MTR',
      '1.000 199.00 160.00 160.00',
      'RICE LONG BODY',
      '5.025 59.00 52.00 261.30',
      'PRO CLEAN CLIP AND FIT',
      '1.000 179.00 139.00 139.00',
      'FORTUNE MUSTARD OIL 1LTR',
      '1.000 280.00 249.00 249.00',
      'CHAATPAT AMLA',
      '0.255 500.00 376.00 95.88',
      'DRY FIG',
      '0.255 2772.0 2218.0 565.59',
      'CASTOR OIL',
      '1.000 105.00 99.00 99.00',
      'PATANJALI GROUNDNUT OIL',
      '1.000 220.00 218.00 218.00',
      'ALMOND REGULAR',
      '0.205 1500.0 1375.0 281.88',
      'CYCLE OM SHANTHI PURE PUJA OIL 500ML (NEW)',
      '1.000 130.00 123.00 123.00',
      'COMFORT BLUE 210ML SURF EXCEL',
      '1.000 61.00 59.00 59.00',
      'MD CUP SAMBRANI',
      '1.000 71.00 60.00 60.00',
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

    final expected = <String, (String, double)>{
      'cashew-w240': ('0.21', 288.75),
      'kelloggs millet muesli fruit and seeds': ('1', 170.00),
      'good night fast card': ('2', 20.00),
      'nandini ghee pouch 500g': ('1', 415.00),
      'homelites rs2': ('1', 9.00),
      'vim new lemon 480ml': ('1', 65.00),
      'rice basmathi loose': ('5.02', 527.10),
      'harpic refreshing marine 500ml': ('1', 115.00),
      'freedom sf oil 1ltr': ('1', 195.00),
      'nylon rope 30mtr': ('1', 160.00),
      'rice long body': ('5.025', 261.30),
      'pro clean clip and fit': ('1', 139.00),
      'fortune mustard oil 1ltr': ('1', 249.00),
      'chaatpat amla': ('0.255', 95.88),
      'dry fig': ('0.255', 565.59),
      'castor oil': ('1', 99.00),
      'patanjali groundnut oil': ('1', 218.00),
      'almond regular': ('0.205', 281.88),
      'cycle om shanthi pure puja oil 500ml (new)': ('1', 123.00),
      'comfort blue 210ml surf excel': ('1', 59.00),
      'md cup sambrani': ('1', 60.00),
      'luvlap diaper pants xxl': ('2', 499.00),
      'cube': ('1', 130.00),
    };

    for (final entry in expected.entries) {
      final item = byName[entry.key];
      expect(item, isNotNull, reason: '"${entry.key}" was not found at all');
      expect(item?.quantity, entry.value.$1, reason: '"${entry.key}" quantity mismatch');
      expect(item?.price, entry.value.$2, reason: '"${entry.key}" price mismatch');
    }

    // Boilerplate must never surface as items.
    for (final noisy in [
      'sales bill', 'bill no', 'date', 'user',
      'time', 'name', 'item name', 'qty', 'mrp', 'rate', 'amt',
      'tot qty', 'tot items', 'mrp total', 'discount', 'net amount',
      'you have saved',
    ]) {
      expect(byName.containsKey(noisy), isFalse, reason: '"$noisy" leaked through as an item');
    }

    expect(parsed.length, expected.length);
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
