import 'package:flutter/material.dart';

import 'dashboard_page.dart';
import 'workout_page.dart';
import 'nutrition_page.dart';
import 'user_info.dart';

/// ============================================================
/// FIT PRO - Store Page
/// ============================================================
/// صفحة متجر المكملات.
///
/// تدعم:
/// - Dark Mode / Light Mode
/// - English / Arabic
/// - RTL للنصوص
/// - Vertical Scroll
/// - Horizontal Categories Scroll
/// - Search
/// - Premium Bundles
/// - Product Grid
/// - Responsive Design
/// - Back Button to Dashboard
/// - Bottom Navigation
/// ============================================================

class StorePage extends StatefulWidget {
  // ==========================================================
  // Callbacks
  // ==========================================================

  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const StorePage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  @override
  State<StorePage> createState() =>
      _StorePageState();
}

/// ============================================================
/// Store State
/// ============================================================

class _StorePageState extends State<StorePage> {
  // ==========================================================
  // Main Color
  // ==========================================================

  static const Color neonGreen =
  Color(0xFF72FF00);

  // ==========================================================
  // Bottom Navigation
  // ==========================================================

  int _selectedIndex = 3;

  // ==========================================================
  // Search Controller
  // ==========================================================

  final TextEditingController _searchController =
  TextEditingController();

  // ==========================================================
  // Selected Category
  // ==========================================================

  int _selectedCategory = 0;

  // ==========================================================
  // Categories
  // ==========================================================

  final List<String> _categoriesEnglish = [
    'All',
    'Protein',
    'Creatine',
    'Pre-Workout',
    'Vitamins',
    'Recovery',
  ];

  final List<String> _categoriesArabic = [
    'الكل',
    'بروتين',
    'كرياتين',
    'ما قبل التمرين',
    'فيتامينات',
    'استشفاء',
  ];

  // ==========================================================
  // Products
  // ==========================================================

  final List<_StoreProduct> _products = [
    _StoreProduct(
      name: 'Whey Pro Isolate',
      arabicName: 'واي برو إيزوليت',
      brand: 'Optimum Nutrition',
      price: '\$54.99',
      rating: '4.8',
      reviews: '2,341',
      category: 'Protein',
      badge: 'BEST SELLER',
      imagePath:
      'assets/images/whey_pro_isolate.png',
    ),

    _StoreProduct(
      name: 'Creatine Monohydrate',
      arabicName: 'كرياتين مونوهيدرات',
      brand: 'Bulk Supplements',
      price: '\$29.99',
      rating: '4.9',
      reviews: '1,892',
      category: 'Creatine',
      badge: 'TOP RATED',
      imagePath:
      'assets/images/creatine_monohydrate.png',
    ),

    _StoreProduct(
      name: 'Pre-Workout Surge',
      arabicName: 'بري ورك آوت سيرج',
      brand: 'C4 Performance',
      price: '\$39.99',
      rating: '4.7',
      reviews: '987',
      category: 'Pre-Workout',
      badge: 'NEW',
      imagePath:
      'assets/images/pre_workout_surge.png',
    ),

    _StoreProduct(
      name: 'BCAA Recovery',
      arabicName: 'BCAA للاستشفاء',
      brand: 'MuscleTech',
      price: '\$34.99',
      rating: '4.6',
      reviews: '756',
      category: 'Recovery',
      badge: '',
      imagePath:
      'assets/images/bcaa_recovery.png',
    ),

    _StoreProduct(
      name: 'Daily Multivitamin',
      arabicName: 'مولتي فيتامين يومي',
      brand: 'FitPro Nutrition',
      price: '\$24.99',
      rating: '4.8',
      reviews: '641',
      category: 'Vitamins',
      badge: 'POPULAR',
      imagePath:
      'assets/images/multivitamin.png',
    ),

    _StoreProduct(
      name: 'Recovery Formula',
      arabicName: 'تركيبة الاستشفاء',
      brand: 'FitPro Labs',
      price: '\$44.99',
      rating: '4.7',
      reviews: '512',
      category: 'Recovery',
      badge: '',
      imagePath:
      'assets/images/recovery_formula.png',
    ),
  ];

  // ==========================================================
  // Open Dashboard
  // ==========================================================

  void _openDashboardPage() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardPage(
          onLocaleChanged:
          widget.onLocaleChanged,
          onThemeChanged:
          widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Open Workout
  // ==========================================================

  void _openWorkoutPage() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutPage(
          onLocaleChanged:
          widget.onLocaleChanged,
          onThemeChanged:
          widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Open Nutrition
  // ==========================================================

  void _openNutritionPage() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => NutritionPage(
          onLocaleChanged:
          widget.onLocaleChanged,
          onThemeChanged:
          widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Filtered Products
  // ==========================================================

  List<_StoreProduct> get _filteredProducts {
    final category =
    _categoriesEnglish[_selectedCategory];

    final query =
    _searchController.text.trim().toLowerCase();

    return _products.where((product) {
      final categoryMatches =
          category == 'All' ||
              product.category == category;

      final searchMatches =
          query.isEmpty ||
              product.name
                  .toLowerCase()
                  .contains(query) ||
              product.brand
                  .toLowerCase()
                  .contains(query);

      return categoryMatches && searchMatches;
    }).toList();
  }

  // ==========================================================
  // Dispose
  // ==========================================================

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    // ========================================================
    // Theme
    // ========================================================

    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    // ========================================================
    // Language
    // ========================================================

    final isArabic =
        Localizations.localeOf(context)
            .languageCode ==
            'ar';

    // ========================================================
    // Colors
    // ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF080908)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF191A19)
        : Colors.white;

    final secondaryTextColor = isDark
        ? Colors.white54
        : const Color(0xFF627064);

    final primaryTextColor = isDark
        ? Colors.white
        : const Color(0xFF111111);

    final borderColor = isDark
        ? const Color(0xFF292A29)
        : const Color(0xFFDCE5DD);

    final categories = isArabic
        ? _categoriesArabic
        : _categoriesEnglish;

    final products =
        _filteredProducts;

    return Scaffold(
      backgroundColor:
      backgroundColor,

      // ======================================================
      // BOTTOM NAVIGATION
      // ======================================================

      bottomNavigationBar:
      _StoreBottomNavigation(
        selectedIndex:
        _selectedIndex,

        isArabic:
        isArabic,

        isDark:
        isDark,

        secondaryTextColor:
        secondaryTextColor,

        // ====================================================
        // HOME
        // ====================================================

        onHomePressed: () {
          setState(() {
            _selectedIndex = 0;
          });

          _openDashboardPage();
        },

        // ====================================================
        // TRAIN
        // ====================================================

        onTrainPressed: () {
          setState(() {
            _selectedIndex = 1;
          });

          _openWorkoutPage();
        },

        // ====================================================
        // NUTRITION
        // ====================================================

        onNutritionPressed: () {
          setState(() {
            _selectedIndex = 2;
          });

          _openNutritionPage();
        },

        // ====================================================
        // STORE
        // ====================================================

        onStorePressed: () {
          setState(() {
            _selectedIndex = 3;
          });
        },

        // ====================================================
        // PROFILE
        // ====================================================

        onProfilePressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserInfoPage(
                onLocaleChanged: widget.onLocaleChanged,
                onThemeChanged: widget.onThemeChanged,
              ),
            ),
          );
        },
      ),

      body: SafeArea(
        child: Stack(
          children: [
            // ==================================================
            // MAIN SCROLLABLE CONTENT
            // ==================================================

            SingleChildScrollView(
              physics:
              const BouncingScrollPhysics(),

              padding:
              const EdgeInsets.fromLTRB(
                22,
                18,
                22,
                30,
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  // ==================================================
                  // HEADER
                  // ==================================================

                  const SizedBox(
                    height: 35,
                  ),

                  Text(
                    isArabic
                        ? 'متجر المكملات'
                        : 'Supplement Store',

                    textDirection:
                    isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style: TextStyle(
                      color:
                      primaryTextColor,

                      fontSize: 27,

                      fontWeight:
                      FontWeight.w900,

                      height: 1.05,
                    ),
                  ),

                  const SizedBox(
                    height: 8,
                  ),

                  Text(
                    isArabic
                        ? 'اختيارات مدعومة بالذكاء الاصطناعي لأهدافك'
                        : 'AI-curated picks for your goals',

                    textDirection:
                    isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style: TextStyle(
                      color:
                      secondaryTextColor,

                      fontSize: 13,

                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),

                  const SizedBox(
                    height: 24,
                  ),

                  // ==================================================
                  // SEARCH BAR
                  // ==================================================

                  Container(
                    height: 52,

                    decoration:
                    BoxDecoration(
                      color:
                      cardColor,

                      borderRadius:
                      BorderRadius.circular(
                        16,
                      ),

                      border:
                      Border.all(
                        color:
                        borderColor,
                      ),
                    ),

                    child: TextField(
                      controller:
                      _searchController,

                      onChanged: (_) {
                        setState(() {});
                      },

                      style: TextStyle(
                        color:
                        primaryTextColor,

                        fontSize:
                        14,
                      ),

                      textDirection:
                      isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,

                      decoration:
                      InputDecoration(
                        border:
                        InputBorder.none,

                        hintText:
                        isArabic
                            ? 'ابحث عن المكملات...'
                            : 'Search supplements...',

                        hintStyle:
                        TextStyle(
                          color:
                          secondaryTextColor,

                          fontSize:
                          14,
                        ),

                        prefixIcon:
                        Icon(
                          Icons.search,
                          color:
                          secondaryTextColor,
                          size:
                          21,
                        ),

                        contentPadding:
                        const EdgeInsets
                            .symmetric(
                          vertical:
                          15,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  // ==================================================
                  // PREMIUM BANNER
                  // ==================================================

                  _PremiumBanner(
                    isArabic:
                    isArabic,

                    isDark:
                    isDark,
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  // ==================================================
                  // CATEGORIES
                  // ==================================================

                  SizedBox(
                    height: 48,

                    child: ListView.builder(
                      scrollDirection:
                      Axis.horizontal,

                      physics:
                      const BouncingScrollPhysics(),

                      itemCount:
                      categories.length,

                      itemBuilder:
                          (context, index) {
                        final selected =
                            _selectedCategory ==
                                index;

                        return Padding(
                          padding:
                          const EdgeInsets
                              .only(
                            right:
                            9,
                          ),

                          child:
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedCategory =
                                    index;
                              });
                            },

                            child:
                            AnimatedContainer(
                              duration:
                              const Duration(
                                milliseconds:
                                180,
                              ),

                              padding:
                              const EdgeInsets
                                  .symmetric(
                                horizontal:
                                19,
                              ),

                              alignment:
                              Alignment.center,

                              decoration:
                              BoxDecoration(
                                color: selected
                                    ? neonGreen
                                    : cardColor,

                                borderRadius:
                                BorderRadius
                                    .circular(
                                  24,
                                ),

                                border:
                                selected
                                    ? null
                                    : Border.all(
                                  color:
                                  borderColor,
                                ),
                              ),

                              child: Text(
                                categories[
                                index],

                                textDirection:
                                isArabic
                                    ? TextDirection
                                    .rtl
                                    : TextDirection
                                    .ltr,

                                style:
                                TextStyle(
                                  color: selected
                                      ? Colors
                                      .black
                                      : secondaryTextColor,

                                  fontSize:
                                  12,

                                  fontWeight:
                                  FontWeight
                                      .w800,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(
                    height: 24,
                  ),

                  // ==================================================
                  // PRODUCT GRID
                  // ==================================================

                  if (products.isEmpty)
                    _EmptyStore(
                      isArabic:
                      isArabic,

                      primaryTextColor:
                      primaryTextColor,

                      secondaryTextColor:
                      secondaryTextColor,
                    )
                  else
                    _ProductGrid(
                      products:
                      products,

                      isArabic:
                      isArabic,

                      isDark:
                      isDark,

                      primaryTextColor:
                      primaryTextColor,

                      secondaryTextColor:
                      secondaryTextColor,

                      cardColor:
                      cardColor,

                      borderColor:
                      borderColor,
                    ),

                  const SizedBox(
                    height: 20,
                  ),
                ],
              ),
            ),

            // ==================================================
            // BACK BUTTON
            // ==================================================

            Positioned(
              top: 4,
              left: 0,

              child: SizedBox(
                width: 42,
                height: 42,

                child: IconButton(
                  onPressed: () {
                    _openDashboardPage();
                  },

                  padding:
                  EdgeInsets.zero,

                  icon: Icon(
                    Icons.chevron_left,

                    // السهم ثابت ناحية الشمال
                    // في العربي والإنجليزي.
                    textDirection:
                    TextDirection.ltr,

                    color:
                    primaryTextColor,

                    size: 28,
                  ),

                  style:
                  IconButton.styleFrom(
                    backgroundColor:
                    cardColor,

                    side:
                    BorderSide(
                      color:
                      borderColor,
                    ),

                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Premium Banner
// ============================================================

class _PremiumBanner
    extends StatelessWidget {
  final bool isArabic;
  final bool isDark;

  const _PremiumBanner({
    required this.isArabic,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 140,
      width: double.infinity,

      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(22),

        child: Stack(
          fit: StackFit.expand,

          children: [
            Image.asset(
              'assets/images/store_banner.png',

              fit: BoxFit.cover,

              errorBuilder:
                  (
                  context,
                  error,
                  stackTrace,
                  ) {
                return Container(
                  decoration:
                  const BoxDecoration(
                    gradient:
                    LinearGradient(
                      colors: [
                        Color(
                          0xFF121914,
                        ),
                        Color(
                          0xFF060806,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            Container(
              decoration:
              const BoxDecoration(
                gradient:
                LinearGradient(
                  colors: [
                    Colors.black,
                    Colors.transparent,
                  ],

                  begin:
                  Alignment.centerLeft,

                  end:
                  Alignment.centerRight,
                ),
              ),
            ),

            Padding(
              padding:
              const EdgeInsets.all(
                20,
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                mainAxisAlignment:
                MainAxisAlignment.center,

                children: [
                  Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal:
                      11,
                      vertical:
                      7,
                    ),

                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFF72FF00,
                      ),

                      borderRadius:
                      BorderRadius.circular(
                        8,
                      ),
                    ),

                    child: Text(
                      isArabic
                          ? 'خصم 20%'
                          : '20% OFF',

                      style:
                      const TextStyle(
                        color:
                        Colors.black,

                        fontSize:
                        10,

                        fontWeight:
                        FontWeight.w900,
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 9,
                  ),

                  Text(
                    isArabic
                        ? 'باقات مميزة'
                        : 'Premium Bundles',

                    style:
                    const TextStyle(
                      color:
                      Colors.white,

                      fontSize:
                      18,

                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  Text(
                    isArabic
                        ? 'اجمع مكملاتك ووفر أكثر'
                        : 'Stack your supplements & save',

                    style:
                    const TextStyle(
                      color:
                      Colors.white70,

                      fontSize:
                      11,

                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Product Grid
// ============================================================

class _ProductGrid
    extends StatelessWidget {
  final List<_StoreProduct> products;

  final bool isArabic;
  final bool isDark;

  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color cardColor;
  final Color borderColor;

  const _ProductGrid({
    required this.products,
    required this.isArabic,
    required this.isDark,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final rows =
    <Widget>[];

    for (
    int i = 0;
    i < products.length;
    i += 2
    ) {
      final first =
      products[i];

      final second =
      i + 1 <
          products.length
          ? products[
      i + 1]
          : null;

      rows.add(
        Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Expanded(
              child:
              _ProductCard(
                product:
                first,

                isArabic:
                isArabic,

                isDark:
                isDark,

                primaryTextColor:
                primaryTextColor,

                secondaryTextColor:
                secondaryTextColor,

                cardColor:
                cardColor,

                borderColor:
                borderColor,
              ),
            ),

            const SizedBox(
              width: 12,
            ),

            Expanded(
              child: second ==
                  null
                  ? const SizedBox()
                  : _ProductCard(
                product:
                second,

                isArabic:
                isArabic,

                isDark:
                isDark,

                primaryTextColor:
                primaryTextColor,

                secondaryTextColor:
                secondaryTextColor,

                cardColor:
                cardColor,

                borderColor:
                borderColor,
              ),
            ),
          ],
        ),
      );

      if (i + 2 <
          products.length) {
        rows.add(
          const SizedBox(
            height: 14,
          ),
        );
      }
    }

    return Column(
      children:
      rows,
    );
  }
}

// ============================================================
// Product Card
// ============================================================

class _ProductCard
    extends StatelessWidget {
  final _StoreProduct product;

  final bool isArabic;
  final bool isDark;

  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color cardColor;
  final Color borderColor;

  const _ProductCard({
    required this.product,
    required this.isArabic,
    required this.isDark,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior:
      Clip.antiAlias,

      decoration:
      BoxDecoration(
        color:
        cardColor,

        borderRadius:
        BorderRadius.circular(
          20,
        ),

        border:
        Border.all(
          color:
          borderColor,

          width:
          0.5,
        ),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment
            .start,

        children: [
          // ==================================================
          // IMAGE
          // ==================================================

          SizedBox(
            height: 140,
            width:
            double.infinity,

            child:
            Stack(
              children: [
                Positioned.fill(
                  child:
                  Image.asset(
                    product
                        .imagePath,

                    fit:
                    BoxFit.cover,

                    errorBuilder:
                        (
                        context,
                        error,
                        stackTrace,
                        ) {
                      return Container(
                        decoration:
                        const BoxDecoration(
                          gradient:
                          LinearGradient(
                            colors: [
                              Color(
                                0xFF232623,
                              ),
                              Color(
                                0xFF101210,
                              ),
                            ],
                          ),
                        ),

                        child:
                        const Center(
                          child:
                          Icon(
                            Icons
                                .fitness_center,

                            color:
                            Colors.white24,

                            size:
                            40,
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ==================================================
                // BADGE
                // ==================================================

                if (product
                    .badge
                    .isNotEmpty)
                  Positioned(
                    top: 10,
                    left: 10,

                    child:
                    Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal:
                        9,
                        vertical:
                        7,
                      ),

                      decoration:
                      BoxDecoration(
                        color:
                        product.badge ==
                            'NEW'
                            ? const Color(
                          0xFF55C8FF,
                        )
                            : const Color(
                          0xFF72FF00,
                        ),

                        borderRadius:
                        BorderRadius
                            .circular(
                          8,
                        ),
                      ),

                      child:
                      Text(
                        isArabic
                            ? _arabicBadge(
                          product
                              .badge,
                        )
                            : product
                            .badge,

                        style:
                        const TextStyle(
                          color:
                          Colors.black,

                          fontSize:
                          8,

                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ==================================================
          // DETAILS
          // ==================================================

          Padding(
            padding:
            const EdgeInsets
                .fromLTRB(
              12,
              11,
              12,
              12,
            ),

            child:
            Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,

              children: [
                Text(
                  product.brand,

                  maxLines:
                  1,

                  overflow:
                  TextOverflow
                      .ellipsis,

                  style:
                  TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize:
                    10,

                    fontWeight:
                    FontWeight.w500,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  isArabic
                      ? product.arabicName
                      : product.name,

                  maxLines:
                  2,

                  overflow:
                  TextOverflow
                      .ellipsis,

                  textDirection:
                  isArabic
                      ? TextDirection
                      .rtl
                      : TextDirection
                      .ltr,

                  style:
                  TextStyle(
                    color:
                    primaryTextColor,

                    fontSize:
                    14,

                    fontWeight:
                    FontWeight.w900,

                    height:
                    1.2,
                  ),
                ),

                const SizedBox(
                  height: 6,
                ),

                Row(
                  children: [
                    const Icon(
                      Icons.star,

                      color:
                      Color(
                        0xFFFFA21A,
                      ),

                      size:
                      13,
                    ),

                    const SizedBox(
                      width: 4,
                    ),

                    Text(
                      '${product.rating} (${product.reviews})',

                      textDirection:
                      TextDirection
                          .ltr,

                      style:
                      TextStyle(
                        color:
                        secondaryTextColor,

                        fontSize:
                        9,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 11,
                ),

                Row(
                  children: [
                    Expanded(
                      child:
                      Text(
                        product
                            .price,

                        textDirection:
                        TextDirection
                            .ltr,

                        style:
                        const TextStyle(
                          color:
                          Color(
                            0xFF72FF00,
                          ),

                          fontSize:
                          16,

                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ),

                    // ==================================================
                    // ADD BUTTON
                    // ==================================================

                    Container(
                      width: 34,
                      height: 34,

                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFF72FF00,
                        ),

                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                      ),

                      child:
                      const Icon(
                        Icons.add,

                        color:
                        Colors.black,

                        size:
                        21,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Empty Store
// ============================================================

class _EmptyStore
    extends StatelessWidget {
  final bool isArabic;

  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _EmptyStore({
    required this.isArabic,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets
          .symmetric(
        vertical: 60,
      ),

      child: Column(
        children: [
          Icon(
            Icons.search_off,

            color:
            secondaryTextColor,

            size: 45,
          ),

          const SizedBox(
            height: 14,
          ),

          Text(
            isArabic
                ? 'لا توجد منتجات'
                : 'No products found',

            style:
            TextStyle(
              color:
              primaryTextColor,

              fontSize:
              16,

              fontWeight:
              FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Store Product Model
// ============================================================

class _StoreProduct {
  final String name;
  final String arabicName;
  final String brand;
  final String price;
  final String rating;
  final String reviews;
  final String category;
  final String badge;
  final String imagePath;

  const _StoreProduct({
    required this.name,
    required this.arabicName,
    required this.brand,
    required this.price,
    required this.rating,
    required this.reviews,
    required this.category,
    required this.badge,
    required this.imagePath,
  });
}

// ============================================================
// Arabic Badge
// ============================================================

String _arabicBadge(
    String badge,
    ) {
  switch (badge) {
    case 'BEST SELLER':
      return 'الأكثر مبيعًا';

    case 'TOP RATED':
      return 'الأعلى تقييمًا';

    case 'NEW':
      return 'جديد';

    case 'POPULAR':
      return 'مشهور';

    default:
      return badge;
  }
}

// ============================================================
// Store Bottom Navigation
// ============================================================

class _StoreBottomNavigation
    extends StatelessWidget {
  final int selectedIndex;

  final bool isArabic;
  final bool isDark;

  final Color secondaryTextColor;

  final VoidCallback onHomePressed;
  final VoidCallback onTrainPressed;
  final VoidCallback onNutritionPressed;
  final VoidCallback onStorePressed;
  final VoidCallback onProfilePressed;

  const _StoreBottomNavigation({
    required this.selectedIndex,
    required this.isArabic,
    required this.isDark,
    required this.secondaryTextColor,
    required this.onHomePressed,
    required this.onTrainPressed,
    required this.onNutritionPressed,
    required this.onStorePressed,
    required this.onProfilePressed,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (
      Icons.home_outlined,
      Icons.home,
      'Home',
      'الرئيسية',
      onHomePressed,
      ),
      (
      Icons.fitness_center_outlined,
      Icons.fitness_center,
      'Train',
      'التمرين',
      onTrainPressed,
      ),
      (
      Icons.restaurant_outlined,
      Icons.restaurant,
      'Nutrition',
      'التغذية',
      onNutritionPressed,
      ),
      (
      Icons.shopping_bag_outlined,
      Icons.shopping_bag,
      'Store',
      'المتجر',
      onStorePressed,
      ),
      (
      Icons.person_outline,
      Icons.person,
      'Profile',
      'الحساب',
      onProfilePressed,
      ),
    ];

    return Container(
      decoration:
      BoxDecoration(
        color: isDark
            ? const Color(
          0xFF0B0C0B,
        )
            : Colors.white,

        border:
        Border(
          top:
          BorderSide(
            color: isDark
                ? const Color(
              0xFF222322,
            )
                : const Color(
              0xFFDCE4DD,
            ),
          ),
        ),
      ),

      child: SafeArea(
        child: Padding(
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 8,
            vertical: 7,
          ),

          child: Row(
            mainAxisAlignment:
            MainAxisAlignment
                .spaceAround,

            children:
            List.generate(
              items.length,
                  (index) {
                final selected =
                    selectedIndex ==
                        index;

                final item =
                items[index];

                return Expanded(
                  child:
                  GestureDetector(
                    onTap:
                    item.$5,

                    child: Column(
                      mainAxisSize:
                      MainAxisSize.min,

                      children: [
                        Icon(
                          selected
                              ? item.$2
                              : item.$1,

                          color: selected
                              ? const Color(
                            0xFF72FF00,
                          )
                              : secondaryTextColor,

                          size:
                          22,
                        ),

                        const SizedBox(
                          height: 4,
                        ),

                        Text(
                          isArabic
                              ? item.$4
                              : item.$3,

                          textDirection:
                          isArabic
                              ? TextDirection
                              .rtl
                              : TextDirection
                              .ltr,

                          style:
                          TextStyle(
                            color: selected
                                ? const Color(
                              0xFF72FF00,
                            )
                                : secondaryTextColor,

                            fontSize:
                            9,

                            fontWeight:
                            selected
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),

                        const SizedBox(
                          height: 3,
                        ),

                        AnimatedContainer(
                          duration:
                          const Duration(
                            milliseconds:
                            200,
                          ),

                          width:
                          selected
                              ? 4
                              : 0,

                          height:
                          selected
                              ? 4
                              : 0,

                          decoration:
                          const BoxDecoration(
                            color:
                            Color(
                              0xFF72FF00,
                            ),

                            shape:
                            BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}