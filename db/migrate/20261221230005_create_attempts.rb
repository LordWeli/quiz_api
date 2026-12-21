class CreateAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :attempts do |t|
      # The (user_id, quiz_id, started_at) index already covers lookups by user_id.
      t.references :user, null: false, foreign_key: true, index: false
      t.references :quiz, null: false, foreign_key: true
      t.datetime :started_at, null: false
      t.datetime :finished_at
      t.integer :correct_count
      t.integer :total_questions
      t.string :notification_status

      t.timestamps

      t.index [ :user_id, :quiz_id, :started_at ]
    end
  end
end
