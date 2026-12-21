class CreateQuestions < ActiveRecord::Migration[8.1]
  def change
    create_table :questions do |t|
      # The (quiz_id, position) index already covers lookups by quiz_id.
      t.references :quiz, null: false, foreign_key: true, index: false
      t.text :body, null: false
      t.text :explanation, null: false
      t.integer :position, null: false

      t.timestamps

      t.index [ :quiz_id, :position ], unique: true
    end
  end
end
