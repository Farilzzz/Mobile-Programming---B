import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:aplikasi_gym/controller/exercise_controller.dart';
import 'package:aplikasi_gym/view/workout/detail_exercise_page.dart';
import 'package:aplikasi_gym/view/widgets/exercise_gif_widget.dart';

class ListAllExercisePage extends StatefulWidget {
  final String categoryName;
  const ListAllExercisePage({super.key, required this.categoryName});

  @override
  State<ListAllExercisePage> createState() => _ListAllExercisePageState();
}

class _ListAllExercisePageState extends State<ListAllExercisePage> {
  String get categoryName => widget.categoryName;
  final ExerciseController controller = Get.isRegistered<ExerciseController>()
      ? Get.find<ExerciseController>()
      : Get.put(ExerciseController());

  final TextEditingController searchController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  static const muscles = <String>[
    'chest',
    'biceps',
    'triceps',
    'abdominals',
    'shoulders',
    'lats',
    'middle_back',
    'traps',
    'quadriceps',
    'calves',
  ];

  @override
  void initState() {
    super.initState();
    controller.runFilter('');
    scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200) {
      if (controller.hasNextPage.value && !controller.isLoadingMore.value) {
        controller.loadMore();
      }
    }
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    searchController.dispose();
    super.dispose();
  }

  String _muscleLabel(String muscle) => muscle
      .split('_')
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1E),
      appBar: AppBar(
        title: const Text(
          'EXERCISES',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF00F0FF),
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: Column(
        children: [
          // === FITUR SEARCH & FILTER BAR ===
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            color: const Color(0xFF1C1C1E),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: searchController,
                  onChanged: (value) => controller.runFilter(value),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: "Cari latihan...",
                    hintStyle: const TextStyle(color: Colors.grey),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF00F0FF),
                    ),
                    suffixIcon: searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: Colors.grey),
                            onPressed: () {
                              searchController.clear();
                              controller.runFilter('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFF2C2C2E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 0,
                      horizontal: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('muscle-selector'),
                  initialValue: muscles.contains(controller.selectedMuscle)
                      ? controller.selectedMuscle
                      : (muscles.contains(categoryName) ? categoryName : null),
                  dropdownColor: const Color(0xFF2C2C2E),
                  decoration: InputDecoration(
                    labelText: 'Target Otot',
                    labelStyle: const TextStyle(color: Colors.white70),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: const Color(0xFF2C2C2E),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  style: const TextStyle(color: Colors.white),
                  items: muscles
                      .map(
                        (muscle) => DropdownMenuItem(
                          value: muscle,
                          child: Text(_muscleLabel(muscle)),
                        ),
                      )
                      .toList(),
                  onChanged: (muscle) {
                    if (muscle == null) return;
                    searchController.clear();
                    controller.setMuscleFilter(muscle);
                  },
                ),
              ],
            ),
          ),

          // === LIST DATA ===
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
                );
              }

              if (controller.errorMessage.value.isNotEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 56,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          controller.errorMessage.value,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00F0FF),
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () => controller.fetchExercises(
                            controller.selectedMuscle,
                          ),
                          icon: const Icon(Icons.refresh, color: Colors.black),
                          label: const Text(
                            "Coba Lagi",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (controller.filteredList.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.fitness_center,
                          size: 50,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          "Latihan tidak ditemukan.",
                          style: TextStyle(color: Colors.grey, fontSize: 15),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF00F0FF),
                            side: const BorderSide(color: Color(0xFF00F0FF)),
                          ),
                          onPressed: () => controller.fetchExercises(
                            controller.selectedMuscle,
                          ),
                          child: const Text("Muat Ulang"),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.all(12),
                itemCount:
                    controller.filteredList.length +
                    (controller.hasNextPage.value ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == controller.filteredList.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      child: Center(
                        child: controller.isLoadingMore.value
                            ? const CircularProgressIndicator(
                                color: Color(0xFF00F0FF),
                              )
                            : TextButton(
                                onPressed: () => controller.loadMore(),
                                child: const Text(
                                  'Muat lebih banyak...',
                                  style: TextStyle(color: Color(0xFF00F0FF)),
                                ),
                              ),
                      ),
                    );
                  }

                  final item = controller.filteredList[index];
                  final gif = item.gifUrl.isNotEmpty
                      ? item.gifUrl
                      : (item.images.isNotEmpty ? item.images.first : '');

                  return Card(
                    color: const Color(0xFF2C2C2E),
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(10),
                      leading: SizedBox(
                        width: 60,
                        height: 60,
                        child: ExerciseGifWidget(
                          gifUrl: gif,
                          fallbackMuscle: item.muscle,
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      title: Text(
                        item.formattedName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            item.muscle.toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFF00F0FF),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (item.equipment.isNotEmpty)
                            Text(
                              "Alat: ${item.equipment}",
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        size: 16,
                        color: Colors.grey,
                      ),
                      onTap: () {
                        Get.to(() => DetailExercisePage(exercise: item));
                      },
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}
