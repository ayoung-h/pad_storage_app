import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const PadSafeApp());
}

class PadSafeApp extends StatelessWidget {
  const PadSafeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const AdminDashboard(),
    );
  }
}

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref('pads');
  final DatabaseReference _boxRef = FirebaseDatabase.instance.ref('box');

  // --- 주요 기능 함수들 ---

  // 0. 보관함 잠금/개방 토글 함수
  void _toggleLock(bool currentLockStatus) async {
    await _boxRef.update({'is_locked': !currentLockStatus});
  }

  // 1. 전체 제출 상태 리셋
  Future<void> _resetAllStatus() async {
    final snapshot = await _dbRef.get();
    if (snapshot.exists) {
      Map data = snapshot.value as Map;
      for (var key in data.keys) {
        await _dbRef.child(key).update({'is_submitted': false});
      }
    }
  }

  //1-1. 전체 분출 확인 팝업
  void _showResetConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('전체 분출 확인'),
        content: const Text('모든 학생의 상태를 초기화하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _resetAllStatus();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
            ),
            child: const Text('확인', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // 2. 학생 1명 개별 추가 팝업
  void _showAddIndividualDialog() {
    TextEditingController nameCtrl = TextEditingController();
    TextEditingController numCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('학생 개별 추가'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: '학생 이름'),
            ),
            TextField(
              controller: numCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '번호 (비워두면 마지막 번호 다음)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              String finalPadId;
              if (numCtrl.text.isNotEmpty) {
                finalPadId = 'pad_${numCtrl.text.padLeft(2, '0')}';
              } else {
                final snapshot = await _dbRef.get();
                int nextNum = 1;
                if (snapshot.exists) {
                  Map data = snapshot.value as Map;
                  for (var k in data.keys) {
                    int n =
                        int.tryParse(k.toString().replaceFirst('pad_', '')) ??
                        0;
                    if (n >= nextNum) nextNum = n + 1;
                  }
                }
                finalPadId = 'pad_${nextNum.toString().padLeft(2, '0')}';
              }
              await _dbRef.child(finalPadId).set({
                'name': nameCtrl.text.trim(),
                'is_submitted': false,
              });
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('추가'),
          ),
        ],
      ),
    );
  }

  // 3. 명단 일괄 등록 팝업 (초기화 옵션 포함)
  void _showBatchRegisterDialog() {
    TextEditingController controller = TextEditingController();
    bool shouldClearExisted = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('명단 일괄 등록'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: '이름을 줄바꿈으로 구분하여 입력',
                  border: OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                title: const Text(
                  '기존 명단 삭제 후 등록',
                  style: TextStyle(fontSize: 14),
                ),
                value: shouldClearExisted,
                onChanged: (val) =>
                    setDialogState(() => shouldClearExisted = val!),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            ElevatedButton(
              onPressed: () async {
                List<String> names = controller.text
                    .split('\n')
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList();
                if (names.isEmpty) return;
                if (shouldClearExisted) await _dbRef.remove();

                int lastNum = 0;
                if (!shouldClearExisted) {
                  final snap = await _dbRef.get();
                  if (snap.exists) {
                    Map data = snap.value as Map;
                    for (var k in data.keys) {
                      int n =
                          int.tryParse(k.toString().replaceFirst('pad_', '')) ??
                          0;
                      if (n > lastNum) lastNum = n;
                    }
                  }
                }
                for (int i = 0; i < names.length; i++) {
                  String padId =
                      'pad_${(lastNum + i + 1).toString().padLeft(2, '0')}';
                  await _dbRef.child(padId).set({
                    'name': names[i],
                    'is_submitted': false,
                  });
                }
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('등록'),
            ),
          ],
        ),
      ),
    );
  }

  // 4. 개별 상태 수정 팝업
  void _showUnpaidConfirmDialog(
    String padId,
    String studentName,
    bool isSubmitted,
  ) {
    if (!isSubmitted) {
      return;
    }
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$studentName 학생 상태 변경'),
        content: const Text('미납 상태로 변경하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              _dbRef.child(padId).update({'is_submitted': false});
              Navigator.pop(context);
            },
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  // 5. 개별 삭제 확인 팝업
  void _showDeleteDialog(String padId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('항목 삭제'),
        content: Text('$padId 학생을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              _dbRef.child(padId).remove();
              Navigator.pop(context);
            },
            child: const Text('삭제', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '패드 보관함 관리',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: _showAddIndividualDialog,
          ),
          IconButton(
            icon: const Icon(Icons.group_add),
            onPressed: _showBatchRegisterDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          StreamBuilder<DatabaseEvent>(
            stream: _boxRef.child('is_locked').onValue,
            builder: (context, snapshot) {
              bool isLocked = true; // 기본값은 잠금 상태
              if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                isLocked = snapshot.data!.snapshot.value as bool;
              }

              return InkWell(
                onTap: () => _toggleLock(isLocked),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 20,
                  ),
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  decoration: BoxDecoration(
                    color: isLocked ? Colors.red.shade50 : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isLocked
                          ? Colors.red.shade200
                          : Colors.green.shade200,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                        color: isLocked ? Colors.red : Colors.green,
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isLocked
                            ? '보관함 상태: 잠김 (열려면 클릭) 🔒'
                            : '보관함 상태: 개방 (닫으려면 클릭) 🔓',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isLocked
                              ? Colors.red.shade700
                              : Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // 기존 실시간 학생 명단 파트 (Expanded 내부)
          Expanded(
            child: StreamBuilder(
              stream: _dbRef.onValue,
              builder: (context, snapshot) {
                if (!snapshot.hasData ||
                    snapshot.data!.snapshot.value == null) {
                  return const Center(
                    child: Text('명단이 비어있습니다.\n상단 버튼을 눌러 학생을 추가하세요.'),
                  );
                }
                Map pads = snapshot.data!.snapshot.value as Map;
                List sortedKeys = pads.keys.toList()..sort();
                int submittedCount = pads.values
                    .where((v) => (v['button_detected'] ?? false) == true)
                    .length;

                return Column(
                  children: [
                    // 현황판
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Text(
                        '수납 완료: $submittedCount / ${sortedKeys.length}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                    // 가변 그리드
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 5,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: sortedKeys.length,
                        itemBuilder: (context, index) {
                          String padId = sortedKeys[index];
                          var data = pads[padId];
                          bool isSub = data['is_submitted'] ?? false;
                          bool btnDetected = data['button_detected'] ?? false;
                          String name = data['name'] ?? 'Unknown';

                          return GestureDetector(
                            onTap: () =>
                                _showUnpaidConfirmDialog(padId, name, isSub),
                            onLongPress: () => _showDeleteDialog(padId),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSub
                                    ? Colors.green.shade100
                                    : Colors.red.shade100,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSub ? Colors.green : Colors.red,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  FittedBox(
                                    child: Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    padId,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                  Icon(
                                    isSub ? Icons.check_circle : Icons.cancel,
                                    color: isSub ? Colors.green : Colors.red,
                                    size: 18,
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: btnDetected
                                              ? Colors.lightGreen
                                              : Colors.grey.shade400,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        btnDetected ? "패드 제출 O" : "패드 제출 X",
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: btnDetected
                                              ? Colors.green.shade700
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showResetConfirmDialog,
        label: const Text('전체 리셋'),
        icon: const Icon(Icons.refresh),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
      ),
    );
  }
}
