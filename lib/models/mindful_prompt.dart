import 'package:flutter/material.dart';
import 'mindful_rule.dart';

/// Types of mindful prompts
enum PromptType {
  awareness,    // Simple awareness notification
  reflection,   // Deeper reflection question
  suggestion,   // Alternative activity suggestion
  celebration,  // Positive reinforcement
  breathing,    // Breathing exercise prompt
}

/// Context for when prompt is shown
enum PromptContext {
  appLaunch,      // When opening a tracked app
  timeThreshold,  // After using app for certain time
  appSwitch,      // When switching between apps frequently
  focusBreak,     // When breaking focus streak
  achievement,    // When reaching a positive milestone
}

/// Mindful prompt for gentle user guidance
class MindfulPrompt {
  final String id;
  final PromptType type;
  final PromptContext context;
  final String title;
  final String message;
  final String? emoji;
  final List<String> suggestions;
  final Duration displayDuration;
  final InterventionLevel level;
  final Color? backgroundColor;
  final Color? textColor;
  final bool isDismissible;
  final String? actionText;
  final String? secondaryActionText;

  MindfulPrompt({
    required this.id,
    required this.type,
    required this.context,
    required this.title,
    required this.message,
    this.emoji,
    this.suggestions = const [],
    this.displayDuration = const Duration(seconds: 5),
    required this.level,
    this.backgroundColor,
    this.textColor,
    this.isDismissible = true,
    this.actionText,
    this.secondaryActionText,
  });

  @override
  String toString() {
    return 'MindfulPrompt(type: $type, title: $title)';
  }
}

/// Predefined mindful prompts for different scenarios
class MindfulPromptTemplates {
  
  /// Subtle awareness prompts
  static List<MindfulPrompt> subtlePrompts() {
    return [
      MindfulPrompt(
        id: 'subtle_time_check',
        type: PromptType.awareness,
        context: PromptContext.timeThreshold,
        title: 'Time Check',
        message: 'You\'ve been using this app for a while',
        emoji: '⏰',
        level: InterventionLevel.subtle,
        displayDuration: const Duration(seconds: 3),
      ),
      MindfulPrompt(
        id: 'subtle_breath',
        type: PromptType.breathing,
        context: PromptContext.appSwitch,
        title: 'Breathe',
        message: 'Take a moment to breathe',
        emoji: '🌬️',
        level: InterventionLevel.subtle,
        displayDuration: const Duration(seconds: 4),
      ),
    ];
  }

  /// Gentle reminder prompts
  static List<MindfulPrompt> gentlePrompts() {
    return [
      MindfulPrompt(
        id: 'gentle_focus_reminder',
        type: PromptType.awareness,
        context: PromptContext.appLaunch,
        title: 'Mindful Moment',
        message: 'What are you hoping to accomplish here?',
        emoji: '🤔',
        level: InterventionLevel.gentle,
        suggestions: ['Quick check', '5 minutes', 'Specific task'],
        actionText: 'Continue',
        secondaryActionText: 'Take a break',
      ),
      MindfulPrompt(
        id: 'gentle_time_awareness',
        type: PromptType.awareness,
        context: PromptContext.timeThreshold,
        title: 'Time Awareness',
        message: 'You\'ve been focused here for 20 minutes',
        emoji: '⏳',
        level: InterventionLevel.gentle,
        suggestions: ['Continue for 10 more minutes', 'Take a short break', 'Switch to something else'],
      ),
    ];
  }

  /// Mindful reflection prompts
  static List<MindfulPrompt> mindfulPrompts() {
    return [
      MindfulPrompt(
        id: 'mindful_intention',
        type: PromptType.reflection,
        context: PromptContext.appLaunch,
        title: 'Set Your Intention',
        message: 'Before diving in, what do you want to achieve?',
        emoji: '🎯',
        level: InterventionLevel.mindful,
        suggestions: ['Learn something new', 'Connect with others', 'Quick entertainment', 'Specific research'],
        displayDuration: const Duration(seconds: 8),
      ),
      MindfulPrompt(
        id: 'mindful_check_in',
        type: PromptType.reflection,
        context: PromptContext.timeThreshold,
        title: 'Mindful Check-in',
        message: 'How are you feeling right now? Is this serving you?',
        emoji: '💭',
        level: InterventionLevel.mindful,
        suggestions: ['Feeling good, continue', 'Time for a break', 'Switch to something productive'],
      ),
    ];
  }

  /// Deep reflection prompts
  static List<MindfulPrompt> reflectivePrompts() {
    return [
      MindfulPrompt(
        id: 'reflective_purpose',
        type: PromptType.reflection,
        context: PromptContext.timeThreshold,
        title: 'Pause & Reflect',
        message: 'You\'ve been here for 45 minutes. What would make you feel accomplished today?',
        emoji: '🌟',
        level: InterventionLevel.reflective,
        suggestions: [
          'Work on a personal project',
          'Connect with a friend',
          'Learn something new',
          'Take care of yourself',
          'Continue mindfully'
        ],
        displayDuration: const Duration(seconds: 10),
        actionText: 'Reflect more',
        secondaryActionText: 'Continue',
      ),
      MindfulPrompt(
        id: 'reflective_values',
        type: PromptType.reflection,
        context: PromptContext.focusBreak,
        title: 'Values Check',
        message: 'Does this align with what you value most?',
        emoji: '⚖️',
        level: InterventionLevel.reflective,
        suggestions: [
          'Yes, this is important to me',
          'Maybe, but I should be mindful',
          'No, I\'d rather do something else'
        ],
      ),
    ];
  }

  /// Get all prompts by level
  static List<MindfulPrompt> getPromptsByLevel(InterventionLevel level) {
    switch (level) {
      case InterventionLevel.subtle:
        return subtlePrompts();
      case InterventionLevel.gentle:
        return gentlePrompts();
      case InterventionLevel.mindful:
        return mindfulPrompts();
      case InterventionLevel.reflective:
        return reflectivePrompts();
    }
  }
}
