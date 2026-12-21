# Quizzes that make the API usable right after setup. Safe to run more than once.
#
# Each option maps its body to whether it is the correct one.
quizzes = [
  {
    title: "AI development fundamentals",
    description: "Core concepts for building with large language models: prompts, tokens, context and sampling.",
    questions: [
      {
        body: "What is a token in a large language model?",
        explanation: "Models read and write text as tokens, which can be whole words, parts of words, " \
          "punctuation or bytes. The split depends on the model's tokenizer, so the same text can have " \
          "different token counts in different models.",
        options: {
          "Always exactly one word" => false,
          "A unit of text, such as a word or part of a word" => true,
          "One complete request sent to the model" => false,
          "A layer of the neural network" => false
        }
      },
      {
        body: "What does a model's context window limit?",
        explanation: "The context window is the maximum number of tokens the model can take into account at " \
          "once. It includes the instructions, the conversation and any documents, and usually the generated " \
          "output too.",
        options: {
          "How many users can call the model at once" => false,
          "How many days the model remembers a conversation" => false,
          "How recent the model's training data is" => false,
          "How many tokens the model can consider at once" => true
        }
      },
      {
        body: "What is a hallucination in a language model's output?",
        explanation: "Models generate likely text and do not check it against a source of truth, so they can " \
          "state false information fluently and with confidence. Reliable sources in the context and " \
          "verification reduce the problem, but do not eliminate it.",
        options: {
          "Plausible content that is false or unsupported" => true,
          "An answer cut off by the output token limit" => false,
          "A refusal to answer an unsafe request" => false,
          "A network error in the middle of a response" => false
        }
      },
      {
        body: "What is the usual effect of lowering the sampling temperature?",
        explanation: "Temperature reshapes the probability distribution used to choose the next token. Lower " \
          "values concentrate it on the most likely tokens, so the output varies less. This does not make the " \
          "output more factual.",
        options: {
          "The answers are guaranteed to be true" => false,
          "The context window becomes larger" => false,
          "The output becomes less varied" => true,
          "The model learns from the conversation" => false
        }
      },
      {
        body: "What is few-shot prompting?",
        explanation: "Few-shot prompting shows the model some examples of the task inside the prompt, so it can " \
          "follow the pattern. The model's weights do not change, unlike in fine-tuning.",
        options: {
          "Retraining the model's weights on a small dataset" => false,
          "Including a few examples of the task in the prompt" => true,
          "Limiting the model to a few output tokens" => false,
          "Sending the same prompt several times and voting" => false
        }
      }
    ]
  },
  {
    title: "LLM applications and agents",
    description: "How applications use language models: retrieval, embeddings, tools, agent loops and evaluation.",
    questions: [
      {
        body: "What does retrieval-augmented generation (RAG) do?",
        explanation: "RAG searches an external source for content relevant to the request and adds it to the " \
          "model's context. The model can then use private or recent information without being retrained.",
        options: {
          "Retrains the model each time a document changes" => false,
          "Compresses the model so it runs on smaller hardware" => false,
          "Adds relevant retrieved content to the model's context" => true,
          "Stores past answers and replays them unchanged" => false
        }
      },
      {
        body: "What is a text embedding?",
        explanation: "An embedding represents text as a vector of numbers. Texts with similar meaning tend to " \
          "have vectors that are close together, which makes semantic search possible.",
        options: {
          "A numeric vector that captures aspects of meaning" => true,
          "An encrypted copy of the original text" => false,
          "A short summary written by the model" => false,
          "A list of the keywords found in the text" => false
        }
      },
      {
        body: "When a model uses a client-side tool, what runs the tool's code?",
        explanation: "The model only returns a structured request with the tool's name and arguments. The " \
          "application decides whether to run it, runs the code and sends the result back, so it can validate " \
          "the arguments and enforce permissions.",
        options: {
          "The model's neural network" => false,
          "The tokenizer" => false,
          "The embedding index" => false,
          "The application that called the model" => true
        }
      },
      {
        body: "What happens in a typical agent loop?",
        explanation: "The model chooses an action, the application runs it, and the result returns to the model " \
          "as context for its next decision. The loop needs a stop condition, such as a finished task or a " \
          "maximum number of steps.",
        options: {
          "The model's weights are updated after every step" => false,
          "The model acts, sees the result and decides what to do next" => true,
          "Every possible action runs once in a fixed order" => false,
          "A user must write each action before it runs" => false
        }
      },
      {
        body: "Why run a fixed evaluation set when changing a prompt?",
        explanation: "Running the same cases before and after a change makes the versions comparable and shows " \
          "regressions that a few manual checks can miss. The set should represent real use, and passing it " \
          "does not prove that every input will work.",
        options: {
          "To increase the size of the context window" => false,
          "To train the model on the expected answers" => false,
          "To prove that the prompt can never fail" => false,
          "To compare versions and detect regressions" => true
        }
      }
    ]
  }
]

ActiveRecord::Base.transaction do
  quizzes.each do |quiz_data|
    quiz = Quiz.find_or_create_by!(title: quiz_data[:title]) do |record|
      record.description = quiz_data[:description]
    end

    quiz_data[:questions].each.with_index(1) do |question_data, position|
      question = quiz.questions.find_or_create_by!(position: position) do |record|
        record.body = question_data[:body]
        record.explanation = question_data[:explanation]
      end

      question_data[:options].each do |body, correct|
        question.options.find_or_create_by!(body: body) { |record| record.correct = correct }
      end
    end
  end
end
