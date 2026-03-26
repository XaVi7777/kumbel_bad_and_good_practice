import 'package:flutter/material.dart';

/// Кейс 2: Декомпозиция виджетов (God Widget → маленькие виджеты)
///
/// Проблема в bad_case:
/// — Один гигантский build-метод на 100+ строк.
/// — Невозможно переиспользовать части UI.
/// — При изменении одного поля (cartCount) перестраивается ВСЁ дерево,
///   включая список, поисковую строку и AppBar.
/// — Сложно читать, тестировать и поддерживать.
///
/// Решение: разбиваем на отдельные виджеты, каждый отвечает за свою зону.

// --- Модель вместо Map<String, dynamic> ---
class Product {
  final String name;
  final int price;
  final String image;
  bool isFavorite;

  Product({
    required this.name,
    required this.price,
    required this.image,
    this.isFavorite = false,
  });
}

// --- Главный экран: собирает виджеты, но не содержит UI-деталей ---
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final List<Product> products = [
    Product(name: 'Кроссовки', price: 5990, image: 'shoe.png'),
    Product(name: 'Футболка', price: 1990, image: 'tshirt.png'),
    Product(name: 'Рюкзак', price: 3490, image: 'bag.png'),
  ];

  int cartCount = 0;
  String searchQuery = '';

  // Фильтрация — отдельный геттер, а не логика внутри build
  List<Product> get filteredProducts {
    if (searchQuery.isEmpty) return products;
    return products
        .where((p) => p.name.toLowerCase().contains(searchQuery.toLowerCase()))
        .toList();
  }

  void _onAddToCart(Product product) {
    setState(() => cartCount++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${product.name} добавлен в корзину')),
    );
  }

  void _onToggleFavorite(Product product) {
    setState(() => product.isFavorite = !product.isFavorite);
  }

  @override
  Widget build(BuildContext context) {
    // build-метод компактный: видно структуру экрана за секунду
    return Scaffold(
      appBar: AppBar(
        title: const Text('Магазин'),
        actions: [
          CartIconButton(count: cartCount),
        ],
      ),
      body: Column(
        children: [
          SearchField(onChanged: (q) => setState(() => searchQuery = q)),
          Expanded(
            child: ProductList(
              products: filteredProducts,
              onAddToCart: _onAddToCart,
              onToggleFavorite: _onToggleFavorite,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Иконка корзины с бейджем ---
// Переиспользуемый виджет: можно вставить в любой AppBar
class CartIconButton extends StatelessWidget {
  final int count;

  const CartIconButton({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(icon: const Icon(Icons.shopping_cart), onPressed: () {}),
        if (count > 0)
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$count',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}

// --- Поле поиска ---
class SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const SearchField({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        decoration: InputDecoration(
          hintText: 'Поиск товаров...',
          prefixIcon: const Icon(Icons.search),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

// --- Список товаров ---
class ProductList extends StatelessWidget {
  final List<Product> products;
  final ValueChanged<Product> onAddToCart;
  final ValueChanged<Product> onToggleFavorite;

  const ProductList({
    super.key,
    required this.products,
    required this.onAddToCart,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: products.length,
      itemBuilder: (context, index) {
        return ProductCard(
          product: products[index],
          onAddToCart: () => onAddToCart(products[index]),
          onToggleFavorite: () => onToggleFavorite(products[index]),
        );
      },
    );
  }
}

// --- Карточка товара ---
// Самостоятельный виджет: легко тестировать отдельно через WidgetTest
class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onAddToCart;
  final VoidCallback onToggleFavorite;

  const ProductCard({
    super.key,
    required this.product,
    required this.onAddToCart,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            _ProductImage(),
            const SizedBox(width: 16),
            Expanded(child: _ProductInfo(product: product)),
            IconButton(
              icon: Icon(
                product.isFavorite ? Icons.favorite : Icons.favorite_border,
                color: product.isFavorite ? Colors.red : Colors.grey,
              ),
              onPressed: onToggleFavorite,
            ),
            ElevatedButton(
              onPressed: onAddToCart,
              child: const Text('В корзину'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.image, size: 40),
    );
  }
}

class _ProductInfo extends StatelessWidget {
  final Product product;

  const _ProductInfo({required this.product});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(product.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('${product.price} ₽',
            style: const TextStyle(fontSize: 16, color: Colors.green)),
      ],
    );
  }
}
