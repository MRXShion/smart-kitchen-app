import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import 'package:translator/translator.dart';
import 'package:simple_barcode_scanner/simple_barcode_scanner.dart';
import 'dart:io';

void main() {
  runApp(SmartKitchenApp());
}

// ==========================================
// 1. กำหนด API Keys
// ==========================================
const String SPOONACULAR_API_KEY = '33fd3567db0f44a6b25e59d8226a2235';
const String USDA_DEMO_KEY = 'DEMO_KEY';
const String GEMINI_API_KEY = 'AQ.Ab8RN6JzunBPFop56ybkeDz0jAtB3CuPbdRJkBFM9aVGjHA_6w';

// ==========================================
// 2. โครงสร้างข้อมูล
// ==========================================
class Ingredient {
  String name;
  String imageUrl;
  DateTime expDate;
  double amount;
  String unit;
  bool isCookingItem;

  Ingredient({
    required this.name,
    required this.imageUrl,
    required this.expDate,
    required this.amount,
    required this.unit,
    this.isCookingItem = true,
  });
}

class RecipeIngredient {
  String name;
  double amountGrams;
  RecipeIngredient({required this.name, required this.amountGrams});
}

class Recipe {
  int id;
  String name;
  String imageUrl;
  List<RecipeIngredient> usedIngredients;
  List<RecipeIngredient> missedIngredients;

  Recipe({required this.id, required this.name, required this.imageUrl, required this.usedIngredients, required this.missedIngredients});
}

List<Ingredient> myFridge = [];

// ==========================================
// 3. ตัวแอปหลัก
// ==========================================
class SmartKitchenApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Kitchen',
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: false),
      home: HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('ตู้เย็นอัจฉริยะ')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.kitchen, size: 80, color: Colors.teal),
            SizedBox(height: 40),

            ElevatedButton.icon(
              icon: Icon(Icons.add_a_photo),
              label: Text('1. นำเข้าวัตถุดิบ'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                minimumSize: Size(300, 50),
              ),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (context) => ScannerScreen()));
                setState(() {});
              },
            ),
            SizedBox(height: 15),

            ElevatedButton.icon(
              icon: Icon(Icons.restaurant_menu),
              label: Text('2. แนะนำเมนู'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                backgroundColor: Colors.orange,
                minimumSize: Size(300, 50),
              ),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (context) => RecipeRecommendationScreen()));
                setState(() {});
              },
            ),
            SizedBox(height: 15),

            ElevatedButton.icon(
              icon: Icon(Icons.inventory),
              label: Text('3. ดูวัตถุดิบในตู้เย็น'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                backgroundColor: Colors.blueGrey,
                minimumSize: Size(300, 50),
              ),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (context) => FridgeInventoryScreen()));
                setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 4. หน้าจอนำเข้าวัตถุดิบ
// ==========================================
class ScannerScreen extends StatefulWidget {
  @override
  _ScannerScreenState createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final TextEditingController _barcodeController = TextEditingController(text: "");
  final TextEditingController _weightController = TextEditingController(text: "500");
  final ImagePicker _picker = ImagePicker();

  bool isLoading = false;
  String fetchedName = "";
  String fetchedImage = "";
  DateTime expDate = DateTime.now();
  String apiLog = "";

  final List<String> _genericWords = [
    'food', 'produce', 'vegetable', 'fruit', 'plant', 'ingredient', 'dish', 'cuisine', 'natural foods', 'local food', 'recipe', 'meal', 'superfood', 'junk food', 'fast food',
    'tableware', 'plate', 'bowl', 'cup', 'glass', 'bottle', 'packaging', 'plastic', 'wood', 'table', 'cutlery', 'spoon', 'fork', 'knife', 'kitchenware',
    'skin', 'hand', 'finger', 'nail', 'person', 'human',
    'liquid', 'drink', 'beverage'
  ];

  Future<void> fetchProductFromBarcode() async {
    if (_barcodeController.text.trim().isEmpty) return;

    setState(() { isLoading = true; apiLog = "🔍 ค้นหาบาร์โค้ด: ${_barcodeController.text}"; });
    final url = 'https://world.openfoodfacts.org/api/v0/product/${_barcodeController.text.trim()}.json';

    String username = 'mrxshion';
    String password = 'Ph@nuph0ng260847';
    String basicAuth = 'Basic ' + base64Encode(utf8.encode('$username:$password'));

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': basicAuth,
          'User-Agent': 'SmartKitchenApp_Title/1.0 (test@example.com)',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 1) {
          String name = data['product']['product_name_en'] ?? data['product']['product_name'] ?? 'noodle';
          String image = data['product']['image_url'] ?? '';
          setState(() { fetchedName = name; fetchedImage = image; });
          await fetchUSDA_ShelfLife(name);
        } else {
          setState(() { apiLog = "❌ ไม่พบสินค้าบาร์โค้ดนี้ในฐานข้อมูลโลก"; });
        }
      } else {
        // 🚨 วางกับดัก OpenFoodFacts
        setState(() { apiLog = "❌ [OpenFoodFacts API] Error: ${response.statusCode}"; });
      }
    } catch (e) {
      // 🚨 วางกับดัก OpenFoodFacts (System)
      setState(() { apiLog = "❌ [OpenFoodFacts System Error]: $e"; });
    }
    setState(() { isLoading = false; });
  }

  Future<void> _scanBarcodeWithCamera() async {
    try {
      var res = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const SimpleBarcodeScannerPage(),
        ),
      );

      if (res is String && res != '-1' && res.isNotEmpty) {
        setState(() {
          _barcodeController.text = res;
        });
        await fetchProductFromBarcode();
      }
    } catch (e) {
      setState(() { apiLog = "❌ ไม่สามารถเปิดกล้องได้: $e"; });
    }
  }

  void _showImageSourceActionSheet() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(Icons.camera_alt, color: Colors.blue),
              title: Text('ถ่ายรูปด้วยกล้อง'),
              onTap: () {
                Navigator.pop(context);
                _processImageHybrid(ImageSource.camera);
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library, color: Colors.purple),
              title: Text('เลือกรูปจากอัลบั้ม'),
              onTap: () {
                Navigator.pop(context);
                _processImageHybrid(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processImageHybrid(ImageSource source) async {
    final XFile? photo = await _picker.pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1024,
    );
    if (photo == null) return;

    setState(() {
      isLoading = true;
      fetchedName = "";
      apiLog = "☁️ กำลังส่งภาพให้ AI วิเคราะห์วัตถุดิบ...";
    });

    try {
      final List<int> imageBytes = await photo.readAsBytes();
      final String base64Image = base64Encode(imageBytes);

      final String prompt = """
      วิเคราะห์วัตถุดิบอาหารและเครื่องดื่มทั้งหมดที่เห็นในภาพนี้ (แยกแยะหลายชิ้นได้)
      ถ้าในภาพไม่มีอาหาร ขนม หรือเครื่องดื่มอยู่เลยแม้แต่ชิ้นเดียว จงตอบกลับมาแค่ [] เท่านั้น ห้ามพิมพ์คำอื่น
      ถ้ามีของกิน ให้ประเมินสถานะ "is_cooking_item" (true = เป็นวัตถุดิบที่เอาไปปรุงอาหารต่อได้ เช่น เนื้อสัตว์ ผัก แป้ง นม เครื่องปรุง / false = เป็นขนมกรุบกรอบ อาหารสำเร็จรูป พร้อมทาน น้ำอัดลม)
      จงประเมินจำนวน (amount) และหน่วยนับ (unit) เป็นภาษาไทยให้ถูกต้องตามหลักสากล:
      - กลุ่มเนื้อสัตว์ / ของแห้ง / ผัก -> ให้ประเมินเป็น "กรัม" หรือ "กิโลกรัม"
      - กลุ่มของเหลว (นม, น้ำผลไม้, น้ำมัน, ซอส, เครื่องดื่ม) -> ให้ประเมินเป็น "มล." หรือ "ลิตร"
      - กลุ่มที่เป็นลูก/ฟอง/ชิ้นชัดเจน -> ให้ประเมินเป็น "ฟอง", "ลูก", "ขวด", "กระป๋อง", "หลอด"
      
      ตอบกลับมาเป็น JSON Array เท่านั้น ห้ามใส่เครื่องหมาย ```json ครอบ รูปแบบนี้เป๊ะๆ:
      [
        {"name": "meiji milk", "amount": 830, "unit": "มล.", "shelf_life": 10, "is_cooking_item": true},
        {"name": "lay nori seaweed chips", "amount": 1, "unit": "ถุง", "shelf_life": 180, "is_cooking_item": false},
        {"name": "coca cola", "amount": 325, "unit": "มล.", "shelf_life": 365, "is_cooking_item": true},
        {"name": "pork", "amount": 300, "unit": "กรัม", "shelf_life": 3, "is_cooking_item": true}
      ]
      """;

      final url = 'https://generativelanguage.googleapis.com/v1/models/gemini-3.1-flash-lite:generateContent?key=' + GEMINI_API_KEY;

      Stopwatch stopwatch = Stopwatch()..start();

      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          "contents": [{
            "parts": [
              {"text": prompt},
              {
                "inlineData": {
                  "mimeType": "image/jpeg",
                  "data": base64Image
                }
              }
            ]
          }]
        }),
      );

      stopwatch.stop();

      double processingTime = stopwatch.elapsedMilliseconds / 1000.0;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        String rawText = data['candidates'][0]['content']['parts'][0]['text'];
        String cleanJson = rawText.replaceAll('```json', '').replaceAll('```', '').trim();

        final List<dynamic> scannedItems = json.decode(cleanJson);

        if (scannedItems.isEmpty) {
          setState(() {
            isLoading = false;
            apiLog = "❌ AI ไม่พบอาหาร (ใช้เวลา $processingTime วินาที)";
          });
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('❌ AI ไม่พบอาหารหรือเครื่องดื่มในภาพนี้'), backgroundColor: Colors.red)
          );
          return;
        }

        List<Ingredient> tempCart = [];
        for (var item in scannedItems) {
          tempCart.add(Ingredient(
            name: (item['name'] ?? 'Food').toString().toLowerCase(),
            imageUrl: '',
            expDate: DateTime.now().add(Duration(days: item['shelf_life'] ?? 7)),
            amount: (item['amount'] as num?)?.toDouble() ?? 1.0,
            unit: item['unit'] ?? 'ชิ้น',
            isCookingItem: item['is_cooking_item'] ?? true,
          ));
        }

        setState(() {
          isLoading = false;
          apiLog = "✅ AI ประมวลผลเสร็จสิ้นใน $processingTime วินาที";
        });

        Navigator.push(context, MaterialPageRoute(builder: (context) => BatchReviewScreen(
            imageFile: photo,
            scannedItems: tempCart,
            processingTime: processingTime
        )));
      } else {
        setState(() { apiLog = "❌ [Gemini API] โดนสกัด! Error: ${response.statusCode}"; });
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('🤖 Gemini API Error ${response.statusCode}: ลองรอสัก 1 นาทีแล้วกดใหม่'),
                backgroundColor: Colors.red
            )
        );
      }
    } catch (e) {
      setState(() { apiLog = "❌ [Cloud Error] ระบบล่ม: $e"; });
    }

    setState(() { isLoading = false; });
  }

  Future<void> fetchUSDA_ShelfLife(String productName) async {
    setState(() { apiLog = "⏳ กำลังคำนวณวันหมดอายุ..."; });
    final url = 'https://api.nal.usda.gov/fdc/v1/foods/search?query=' + productName + '&api_key=' + USDA_DEMO_KEY;
    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        int shelfLife = 7;
        if (data['foods'] != null && data['foods'].isNotEmpty) {
          String category = data['foods'][0]['foodCategory']?.toLowerCase() ?? '';
          if (category.contains('meat') || category.contains('pork') || category.contains('beef')) shelfLife = 3;
          else if (category.contains('egg')) shelfLife = 14;
          else if (category.contains('vegetable')) shelfLife = 5;
          else if (category.contains('fruit')) shelfLife = 7;

          setState(() {
            apiLog = "✅ จัดกลุ่ม: $category -> อายุ $shelfLife วัน";
            expDate = DateTime.now().add(Duration(days: shelfLife));
          });
        }
      } else {
        setState(() {
          apiLog = "❌ [USDA API] Error: ${response.statusCode} (ใช้ค่า Default 7 วันไปก่อน)";
          expDate = DateTime.now().add(Duration(days: 7)); // กันแอปค้าง
        });
      }
    } catch (e) {
      setState(() { apiLog = "❌ [USDA System Error]: $e"; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('เพิ่มวัตถุดิบ')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _barcodeController,
                    decoration: InputDecoration(
                      labelText: 'รหัสบาร์โค้ด',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
                ),
                SizedBox(width: 5),

                Container(
                  decoration: BoxDecoration(color: Colors.teal, borderRadius: BorderRadius.circular(4)),
                  child: IconButton(
                    icon: Icon(Icons.qr_code_scanner, color: Colors.white),
                    tooltip: 'เปิดกล้องสแกน',
                    onPressed: _scanBarcodeWithCamera,
                  ),
                ),
                SizedBox(width: 5),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14)),
                  onPressed: fetchProductFromBarcode,
                  child: Text('ค้นหา'),
                )
              ],
            ),
            SizedBox(height: 15),

            ElevatedButton.icon(
              icon: Icon(Icons.image_search, size: 28),
              label: Text('AI วิเคราะห์ภาพ', style: TextStyle(fontSize: 16)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, padding: EdgeInsets.symmetric(vertical: 15)),
              onPressed: _showImageSourceActionSheet,
            ),
            SizedBox(height: 10),
            Text(apiLog, style: TextStyle(color: Colors.blue[800], fontStyle: FontStyle.italic)),
            Divider(height: 30, thickness: 2),

            if (isLoading) Center(child: CircularProgressIndicator()),

            if (fetchedName.isNotEmpty && !isLoading) ...[
              if (fetchedImage.isNotEmpty) Center(child: Image.network(fetchedImage, height: 100)),
              SizedBox(height: 10),
              Text('พบข้อมูล: ${fetchedName.toUpperCase()}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              SizedBox(height: 15),
              TextField(
                controller: _weightController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'ระบุน้ำหนักที่ซื้อมา (กรัม)', border: OutlineInputBorder(), prefixIcon: Icon(Icons.scale)),
              ),
              SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('หมดอายุ: ${expDate.day}/${expDate.month}/${expDate.year}', style: TextStyle(fontSize: 18, color: Colors.red)),
                  TextButton.icon(icon: Icon(Icons.edit), label: Text('แก้'), onPressed: () async {
                    DateTime? picked = await showDatePicker(context: context, initialDate: expDate, firstDate: DateTime.now(), lastDate: DateTime(2030));
                    if (picked != null) setState(() => expDate = picked);
                  })
                ],
              ),
              SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: EdgeInsets.all(15)),
                child: Text('บันทึกเข้าตู้เย็น', style: TextStyle(fontSize: 18)),
                onPressed: () {
                  double weight = double.tryParse(_weightController.text) ?? 500.0;
                  myFridge.add(Ingredient(name: fetchedName, imageUrl: fetchedImage, expDate: expDate, amount: weight, unit: 'กรัม', isCookingItem: true));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('บันทึกสำเร็จ!')));
                  Navigator.pop(context);
                },
              )
            ]
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 5. หน้าลิสต์เมนูอาหาร
// ==========================================
class RecipeRecommendationScreen extends StatefulWidget {
  @override
  _RecipeRecommendationScreenState createState() => _RecipeRecommendationScreenState();
}

class _RecipeRecommendationScreenState extends State<RecipeRecommendationScreen> {
  bool isLoading = true;
  List<Recipe> recommendedRecipes = [];

  @override
  void initState() {
    super.initState();
    fetchRecipesFromSpoonacular();
  }

  Future<void> fetchRecipesFromSpoonacular() async {
    if (myFridge.isEmpty) {
      setState(() => isLoading = false);
      return;
    }

    List<Ingredient> cookingItems = myFridge.where((item) => item.isCookingItem == true).toList();

    cookingItems.sort((a, b) => a.expDate.compareTo(b.expDate));

    int itemsToTake = cookingItems.length > 2 ? 2 : cookingItems.length;
    List<Ingredient> queryIngredients = cookingItems.sublist(0, itemsToTake);

    Map<String, String> secretThesaurus = {
      'winter melon': 'zucchini',
      'wax gourd': 'zucchini',
      'morning glory': 'spinach',
      'water spinach': 'spinach',
      'holy basil': 'basil',
      'thai basil': 'basil',
    };

    String ingredientsQuery = queryIngredients.map((item) {
      String cleanName = item.name.toLowerCase().trim();
      return secretThesaurus[cleanName] ?? cleanName;
    }).join(',');

    final url = 'https://api.spoonacular.com/recipes/findByIngredients?ingredients=' + ingredientsQuery + '&number=100&apiKey=' + SPOONACULAR_API_KEY;

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        List<Recipe> fetchedRecipes = [];

        for (var item in data) {
          List<RecipeIngredient> usedIngs = [];
          List<RecipeIngredient> missedIngs = [];

          for (var used in item['usedIngredients']) {
            usedIngs.add(RecipeIngredient(name: used['name'], amountGrams: (used['amount'] as num).toDouble() * 30.0));
          }

          for (var missed in item['missedIngredients']) {
            String missedName = missed['name'].toString().toLowerCase();
            bool foundInFullFridge = false;

            for (var fridgeItem in myFridge) {
              String fridgeName = fridgeItem.name.toLowerCase();
              if (fridgeName.contains(missedName) || missedName.contains(fridgeName)) {
                foundInFullFridge = true;
                break;
              }
            }

            if (foundInFullFridge) {
              usedIngs.add(RecipeIngredient(name: missed['name'], amountGrams: (missed['amount'] as num).toDouble() * 30.0));
            } else {
              missedIngs.add(RecipeIngredient(name: missed['name'], amountGrams: (missed['amount'] as num).toDouble() * 30.0));
            }
          }

          fetchedRecipes.add(Recipe(
              id: item['id'],
              name: item['title'],
              imageUrl: item['image'],
              usedIngredients: usedIngs,
              missedIngredients: missedIngs
          ));
        }

        fetchedRecipes = fetchedRecipes.where((r) => r.missedIngredients.length <= 2).toList();

        fetchedRecipes.sort((a, b) => a.missedIngredients.length.compareTo(b.missedIngredients.length));

        setState(() { recommendedRecipes = fetchedRecipes; });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('🍳 Spoonacular API Error: ${response.statusCode}'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 5),
            )
        );
      }
    } catch (e) {
      print("Error: $e");
    }
    setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('เมนูอาหารแนะนำ'), backgroundColor: Colors.orange),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : recommendedRecipes.isEmpty
          ? Center(child: Text('ไม่พบสูตรอาหารที่ตรงกับเงื่อนไข (ขาดเกิน 2 อย่าง)'))
          : ListView.builder(
        itemCount: recommendedRecipes.length,
        itemBuilder: (context, index) {
          Recipe recipe = recommendedRecipes[index];
          return Card(
            margin: EdgeInsets.all(10),
            child: ListTile(
              leading: (recipe.imageUrl.isEmpty)
                  ? Image.asset('assets/images/no_food_icon.jpg', width: 100, height: 150, fit: BoxFit.cover)
                  : Image.network(
                'https://wsrv.nl/?url=' + Uri.encodeComponent(recipe.imageUrl),
                width: 100,
                height: 150,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Image.asset('assets/images/no_food_icon.jpg', width: 100, height: 150, fit: BoxFit.cover);
                },
              ),
              title: Text(recipe.name, style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('ของที่เรามี: ${recipe.usedIngredients.length} | ของที่ขาด: ${recipe.missedIngredients.length}'),
              trailing: Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => RecipeDetailScreen(recipe: recipe)));
              },
            ),
          );
        },
      ),
    );
  }
}

// ==========================================
// 6. หน้าดูรายละเอียดสูตรอาหาร
// ==========================================
class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;
  RecipeDetailScreen({required this.recipe});

  @override
  _RecipeDetailScreenState createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  final translator = GoogleTranslator();

  bool isLoadingDetails = true;
  String instructionsThai = "";
  String recipeNameThai = "";
  String sourceUrl = "";
  int readyInMinutes = 0;

  @override
  void initState() {
    super.initState();
    _fetchRecipeDetails();
  }

  Future<void> _fetchRecipeDetails() async {
    final url = 'https://api.spoonacular.com/recipes/' + widget.recipe.id.toString() + '/information?apiKey=' + SPOONACULAR_API_KEY;
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        String rawInstructions = data['instructions'] ?? "No instructions found.";
        String cleanInstructions = _stripHtml(rawInstructions);

        var translatedInst = await translator.translate(cleanInstructions, from: 'en', to: 'th');
        var translatedName = await translator.translate(widget.recipe.name, from: 'en', to: 'th');

        setState(() {
          instructionsThai = translatedInst.text;
          recipeNameThai = translatedName.text;
          readyInMinutes = data['readyInMinutes'] ?? 0;
          sourceUrl = data['sourceUrl'] ?? "";
          isLoadingDetails = false;
        });
      }
    } catch (e) {
      setState(() => isLoadingDetails = false);
    }
  }

  Future<void> _launchUrl() async {
    if (sourceUrl.isNotEmpty) {
      final Uri url = Uri.parse(sourceUrl);
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ไม่สามารถเปิดเว็บได้')));
      }
    }
  }

  void _cookAndDeduct() {
    for (var reqItem in widget.recipe.usedIngredients) {
      for (int i = 0; i < myFridge.length; i++) {
        if (myFridge[i].name.toLowerCase().contains(reqItem.name.toLowerCase()) ||
            reqItem.name.toLowerCase().contains(myFridge[i].name.toLowerCase())) {

          myFridge[i].amount -= reqItem.amountGrams;

          if (myFridge[i].amount <= 0) {
            myFridge.removeAt(i);
            i--;
          }
          break;
        }
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('🍳 ทำอาหารสำเร็จ! ตัดสต๊อกวัตถุดิบเรียบร้อย'), backgroundColor: Colors.teal)
    );
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  String _stripHtml(String htmlString) {
    RegExp exp = RegExp(r"<[^>]*>", multiLine: true, caseSensitive: true);
    return htmlString.replaceAll(exp, '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('รายละเอียดเมนู'), backgroundColor: Colors.orange),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            (widget.recipe.imageUrl.isEmpty)
                ? Image.asset('assets/images/no_food_icon.jpg', height: 200, width: double.infinity, fit: BoxFit.cover)
                : Image.network(
              'https://wsrv.nl/?url=' + Uri.encodeComponent(widget.recipe.imageUrl),
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Image.asset('assets/images/no_food_icon.jpg', height: 200, width: double.infinity, fit: BoxFit.cover);
              },
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  isLoadingDetails
                      ? Text(widget.recipe.name, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold))
                      : Text(recipeNameThai, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),

                  if (!isLoadingDetails) Text('(${widget.recipe.name})', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
                  SizedBox(height: 5),

                  if (!isLoadingDetails) Text('⏱️ ใช้เวลาเตรียม: $readyInMinutes นาที', style: TextStyle(color: Colors.grey[700])),

                  SizedBox(height: 20),
                  Text('🟢 ส่วนผสมที่มีในตู้เย็น:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                  ...widget.recipe.usedIngredients.map((ing) => Text('- ${ing.name} (หัก ${ing.amountGrams.toStringAsFixed(0)}g)')).toList(),

                  SizedBox(height: 10),
                  Text('🔴 ส่วนผสมที่ต้องซื้อเพิ่ม:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red)),
                  if (widget.recipe.missedIngredients.isEmpty) Text('- คุณมีของครบแล้ว!')
                  else ...widget.recipe.missedIngredients.map((ing) => Text('- ${ing.name}')).toList(),

                  Divider(height: 30, thickness: 2),
                  Text('📖 ขั้นตอนการทำ:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),

                  isLoadingDetails
                      ? Center(child: Column(children: [CircularProgressIndicator(), SizedBox(height: 10), Text('กำลังแปลภาษา...')]))
                      : Text(instructionsThai.isEmpty ? "ไม่พบวิธีทำ" : instructionsThai, style: TextStyle(fontSize: 16, height: 1.5)),

                  SizedBox(height: 20),
                  if (!isLoadingDetails && sourceUrl.isNotEmpty)
                    OutlinedButton.icon(
                      icon: Icon(Icons.open_in_browser),
                      label: Text('ดูสูตรต้นฉบับบนเว็บไซต์'),
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.symmetric(vertical: 12)),
                      onPressed: _launchUrl,
                    ),

                  SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton.icon(
                      icon: Icon(Icons.check_circle, size: 28),
                      label: Text('ยืนยันทำเมนูนี้', style: TextStyle(fontSize: 18)),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                      onPressed: _cookAndDeduct,
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 7. หน้าดูสต๊อกวัตถุดิบ (Inventory)
// ==========================================
class FridgeInventoryScreen extends StatefulWidget {
  @override
  _FridgeInventoryScreenState createState() => _FridgeInventoryScreenState();
}

class _FridgeInventoryScreenState extends State<FridgeInventoryScreen> {
  @override
  Widget build(BuildContext context) {
    myFridge.sort((a, b) => a.expDate.compareTo(b.expDate));

    return Scaffold(
      appBar: AppBar(title: Text('วัตถุดิบในตู้เย็น'), backgroundColor: Colors.blueGrey),
      body: myFridge.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.kitchen, size: 80, color: Colors.grey),
            SizedBox(height: 15),
            Text('ตู้เย็นว่างเปล่า!', style: TextStyle(fontSize: 18, color: Colors.grey[700])),
          ],
        ),
      )
          : ListView.builder(
        itemCount: myFridge.length,
        itemBuilder: (context, index) {
          var item = myFridge[index];
          int daysLeft = item.expDate.difference(DateTime.now()).inDays;

          return Card(
            margin: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            elevation: 2,
            child: ListTile(
              leading: item.imageUrl.isNotEmpty
                  ? Image.network(item.imageUrl, width: 50, height: 50, fit: BoxFit.cover, errorBuilder: (c, e, s) => Icon(Icons.fastfood))
                  : Icon(Icons.fastfood, size: 40),
              title: Text(item.name.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 4),
                  Text('ปริมาณคงเหลือ: ${item.amount.toStringAsFixed(0)} ${item.unit}', style: TextStyle(color: Colors.blue[800])),
                  Text(
                    'หมดอายุใน: ${daysLeft >= 0 ? '$daysLeft วัน' : 'หมดอายุแล้ว!'}',
                    style: TextStyle(color: daysLeft <= 3 ? Colors.red : Colors.grey[700]),
                  ),
                ],
              ),
              isThreeLine: true,
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'โยนทิ้ง',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text('ยืนยันการลบ'),
                      content: Text('ต้องการโยน "${item.name}" ทิ้งใช่หรือไม่?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context), child: Text('ยกเลิก')),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          onPressed: () {
                            setState(() { myFridge.removeAt(index); });
                            Navigator.pop(context);
                          },
                          child: Text('โยนทิ้ง'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

// ==============================================================
// หน้าจอตรวจรับและแก้ไขรายการสินค้าก่อนเข้าตู้เย็น (Batch Review)
// ==============================================================
class BatchReviewScreen extends StatefulWidget {
  final XFile imageFile;
  final List<Ingredient> scannedItems;
  final double processingTime;

  BatchReviewScreen({required this.imageFile, required this.scannedItems, required this.processingTime});

  @override
  _BatchReviewScreenState createState() => _BatchReviewScreenState();
}

class _BatchReviewScreenState extends State<BatchReviewScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('ตรวจรับรายการ (${widget.scannedItems.length} ชิ้น)'),
        backgroundColor: Colors.purple,
      ),
      body: Column(
        children: [
          Container(
            height: 180,
            width: double.infinity,
            color: Colors.black12,
            child: kIsWeb
                ? Image.network(widget.imageFile.path, fit: BoxFit.cover)
                : Image.file(File(widget.imageFile.path), fit: BoxFit.cover),
          ),

          Container(
            padding: EdgeInsets.all(8),
            color: Colors.amber[100],
            child: Row(
              children: [
                Icon(Icons.speed, color: Colors.blue[900]),
                SizedBox(width: 8),
                Expanded(
                  child: Text('⚡ AI ใช้เวลาคิด: ${widget.processingTime.toStringAsFixed(2)} วินาที\nตรวจสอบและแก้ไขข้อมูลก่อนนำเข้าได้เลย',
                      style: TextStyle(fontSize: 12, color: Colors.black87)),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView.builder(
              itemCount: widget.scannedItems.length,
              itemBuilder: (context, index) {
                var item = widget.scannedItems[index];
                return Card(
                  margin: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  elevation: 2,
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                initialValue: item.name.toUpperCase(),
                                style: TextStyle(fontWeight: FontWeight.bold),
                                decoration: InputDecoration(labelText: 'ชื่อวัตถุดิบ', isDense: true),
                                onChanged: (val) => item.name = val,
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () {
                                setState(() { widget.scannedItems.removeAt(index); });
                              },
                            )
                          ],
                        ),
                        SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                initialValue: item.amount.toStringAsFixed(0),
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(labelText: 'ปริมาณ', isDense: true),
                                onChanged: (val) => item.amount = double.tryParse(val) ?? 1.0,
                              ),
                            ),
                            SizedBox(width: 8),

                            Expanded(
                              flex: 1,
                              child: TextFormField(
                                initialValue: item.unit,
                                decoration: InputDecoration(labelText: 'หน่วย', isDense: true),
                                onChanged: (val) => item.unit = val,
                              ),
                            ),
                            SizedBox(width: 8),

                            Expanded(
                              flex: 2,
                              child: InkWell(
                                onTap: () async {
                                  DateTime? picked = await showDatePicker(
                                      context: context, initialDate: item.expDate,
                                      firstDate: DateTime.now(), lastDate: DateTime(2030)
                                  );
                                  if (picked != null) setState(() => item.expDate = picked);
                                },
                                child: InputDecorator(
                                  decoration: InputDecoration(labelText: 'วันหมดอายุ', isDense: true),
                                  child: Text('${item.expDate.day}/${item.expDate.month}/${item.expDate.year}',
                                      style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold, fontSize: 11)),
                                ),
                              ),
                            )
                          ],
                        )
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Container(
            padding: EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(blurRadius: 5, color: Colors.black12)]),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                icon: Icon(Icons.check_circle),
                label: Text('ยืนยันนำเข้าตู้เย็น (${widget.scannedItems.length} รายการ)', style: TextStyle(fontSize: 16)),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () {
                  myFridge.addAll(widget.scannedItems);

                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('🎉 บันทึก ${widget.scannedItems.length} รายการเข้าตู้เย็นเรียบร้อย!'))
                  );

                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
              ),
            ),
          )
        ],
      ),
    );
  }
}