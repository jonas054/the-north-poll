require 'test_helper'

class PollControllerTest < ActionDispatch::IntegrationTest
  test 'root page presents join and create alternatives' do
    get 'http://www.example.com/'

    assert_response :success
    assert_select 'h2.root-choice-heading', text: 'Choose an option'
    assert_select 'table.root-options tr td.root-option', count: 2
    assert_select 'td.root-option h2', text: 'Join an existing poll'
    assert_select "form[action='/poll/get']"
    assert_select 'td.root-option h2', text: 'Create a new poll'
    assert_select "a.root-action[href='/poll']", text: 'Create new poll'
  end

  test 'should redirect create' do
    assert_equal 2, Poll.count
    post 'http://www.example.com/poll',
         params: { title: 'Jonas', scale: { list: 'Yes,No' } }
    assert_response :redirect
    assert_redirected_to %r{/poll/create_linked/\d+}
    assert_equal 3, Poll.count
    assert_equal 'Jonas', Poll.last.title
    assert_equal 'Yes,No', Poll.last.scale.list
  end

  test 'should accept the authenticity token rendered for the new poll form' do
    original_allow_forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    get 'http://www.example.com/poll'
    token = css_select('form input[name="authenticity_token"]').first['value']

    post 'http://www.example.com/poll',
         params: {
           authenticity_token: token,
           title: 'CSRF regression poll',
           scale: { list: 'Yes,No' }
         }

    assert_response :redirect
    assert_redirected_to %r{/poll/create_linked/\d+}
  ensure
    ActionController::Base.allow_forgery_protection = original_allow_forgery_protection
  end

  test 'should show a poll' do
    get 'http://www.example.com/poll/22'
    assert_response :success
  end

  test 'should show a list' do
    get 'http://www.example.com/poll/list/22'
    assert_response :success
  end

  test 'should show results' do
    get 'http://www.example.com/poll/22/results'
    assert_response :success
  end

  test 'create linked lists every poll in the chain with vote and edit links' do
    scale = Scale.create!(list: '1,2,3')
    first = Poll.create!(title: 'A', scale:, key: '1111')
    second = Poll.create!(title: 'B', scale:, key: '2222', previous_poll_id: first.id)
    third = Poll.create!(title: 'C', scale:, key: '3333', previous_poll_id: second.id)
    first.update!(next_poll_id: second.id)
    second.update!(next_poll_id: third.id)

    get "http://www.example.com/poll/create_linked/#{third.id}",
        params: { key: third.key }

    assert_response :success
    assert_includes response.body, "/poll/title/#{third.id}?linked=true"

    [first, second, third].each do |poll|
      assert_select "a[href='/poll/#{poll.id}?qr&key=#{poll.key}']", text: poll.title
      assert_select(
        "a[href='/poll/#{poll.id}?qr&key=#{poll.key}&editkey=#{poll.editkey}']",
        text: poll.title
      )
    end
  end

  test 'linked polling returns every poll in the chain' do
    scale = Scale.create!(list: '1,2,3')
    first = Poll.create!(title: 'A', scale:, key: '1111')
    second = Poll.create!(title: 'B', scale:, key: '2222', previous_poll_id: first.id)
    first.update!(next_poll_id: second.id)

    get "http://www.example.com/poll/title/#{second.id}", params: { linked: 'true' }

    assert_response :success
    assert_select "a[href='/poll/#{first.id}?qr&key=#{first.key}']", text: 'A'
    assert_select "a[href='/poll/#{second.id}?qr&key=#{second.key}']", text: 'B'
  end

  test 'results polling should preserve the editor editkey' do
    scale = Scale.create!(list: '1,2,3')
    first = Poll.create!(title: 'A', scale:, key: '1234')
    second = Poll.create!(title: 'B', scale:, key: '5678',
                         previous_poll_id: first.id)
    first.update!(next_poll_id: second.id)

    get "http://www.example.com/poll/#{first.id}/results",
        params: { vote: '2', editkey: first.editkey }

    assert_response :success
    assert_includes response.body,
                    "/poll/#{first.id}/single_results?vote=2&editkey=#{first.editkey}"
    assert_not_includes response.body, '&amp;editkey'

    get "http://www.example.com/poll/#{first.id}/single_results",
        params: { vote: '2', editkey: first.editkey }

    assert_response :success
    assert_includes response.body,
                    "/poll/#{second.id}?key=#{second.key}&amp;editkey=#{second.editkey}"
  end

  test 'should remove old polls from database' do
    assert_equal ['First poll', 'Second poll'], Poll.all.map(&:title)
    assert_equal 2, Vote.count
    assert_equal 2, Scale.count

    # Make a poll and all its votes too old to keep.
    poll = Vote.last.poll
    poll.update(updated_at: 1.year.ago)
    poll.votes.each { |vote| vote.update(updated_at: 1.year.ago) }

    # Create a new poll.
    post 'http://www.example.com/poll',
         params: { title: 'New poll', scale: { list: 'Yes,No' } }

    # A new poll is created and the old one is removed.
    assert_equal ['Second poll', 'New poll'], Poll.all.map(&:title)
    # The votes belonging to that poll are also removed.
    assert_equal 0, Vote.count
    # The scale that no longer has any polls is also removed.
    assert_equal 1, Scale.count
  end

  test 'should archive old votes' do
    post 'http://www.example.com/poll',
         params: { title: 'ABC', scale: { list: 'Yes,No' } }
    poll = Poll.where(title: 'ABC').first
    poll.votes << Vote.create(updated_at: 1.year.ago) << Vote.create
    assert_not poll.votes.first.is_archived
    assert_not poll.votes.last.is_archived
    get "http://www.example.com/poll/#{poll.id}"
    assert_response :success
    assert poll.votes.first.is_archived
    assert_not poll.votes.last.is_archived
  end
end
