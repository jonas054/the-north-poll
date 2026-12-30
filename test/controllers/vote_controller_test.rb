require 'test_helper'

class VoteControllerTest < ActionDispatch::IntegrationTest
  test 'should render vote filters as segmented radio buttons' do
    get 'http://www.example.com/vote?hide_archived=true&hide_empty=false'

    assert_response :success
    assert_select 'form.vote-filters[action="/vote"][method="get"]'
    assert_select 'legend', text: 'Archived votes'
    assert_select 'legend', text: 'Empty series'
    assert_select 'input[type="radio"][name="hide_archived"][checked]', count: 1
    assert_select 'input[type="radio"][name="hide_archived"][value="true"][checked]'
    assert_select 'input[type="radio"][name="hide_empty"][value="false"][checked]'
    assert_select 'input[type="radio"][name="hide_empty"][checked]', count: 1
    assert_select 'label', text: 'Show', count: 2
    assert_select 'label', text: 'Hide', count: 2
  end

  test 'should create vote and redirect to results' do
    assert_equal 2, votes.size
    assert_equal 2, Vote.all.size
    post 'http://www.example.com/vote',
         params: { poll: { id: 22 }, vote: { value: '10' } }
    assert_redirected_to %r{/poll/22/results}
    assert_equal 3, Vote.all.size
    assert_equal '10', Vote.last.content
    assert_equal 22, Vote.last.poll_id
  end

  test 'should wrap a long poll series in its own scroll area' do
    scale = Scale.create!(list: '1,2,3')
    previous = nil
    alphabet = ('A'..'Z').to_a

    alphabet.each_with_index do |title, index|
      poll = Poll.create!(title:, scale:, key: (10_000 + index).to_s,
                          previous_poll_id: previous&.id)
      previous&.update!(next_poll_id: poll.id)
      previous = poll
    end

    get 'http://www.example.com/vote'

    assert_response :success
    assert_select '.poll-series' do |series|
      matching_series = series.count do |element|
        element.css('th').map { |header| header.text.strip } == alphabet
      end
      assert_equal 1, matching_series
    end
  end
end
