
import 'package:flutter_test/flutter_test.dart';
import 'package:smartkasir_app/models/cart_item.dart';
import 'package:smartkasir_app/models/produk.dart';

void main() {
  test('CartItem menghitung subtotal dan membatasi kuantiti sesuai stok', () {
    const produk = Produk(
      kodeProduk: 'PRD-TEST',
      nama: 'Produk Uji',
      kategori: 'Snack',
      hargaBeli: 1000,
      hargaJual: 2000,
      stok: 2,
      gambarUrl: '',
    );

    final item = CartItem(produk: produk);
    expect(item.subtotal, 2000);

    expect(item.tambahKuantiti(), true);
    expect(item.subtotal, 4000);

    expect(item.tambahKuantiti(), false);
    expect(item.kuantiti, 2);
  });
}
