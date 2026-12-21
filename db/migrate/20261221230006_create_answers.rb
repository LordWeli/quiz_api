class CreateAnswers < ActiveRecord::Migration[8.1]
  def change
    create_table :answers do |t|
      # The (attempt_id, question_id) index already covers lookups by attempt_id.
      t.references :attempt, null: false, foreign_key: true, index: false
      t.references :question, null: false, foreign_key: true
      t.references :option, null: false, foreign_key: true

      t.timestamps

      t.index [ :attempt_id, :question_id ], unique: true
    end
  end
end
