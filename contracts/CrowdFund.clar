;; title: CrowdFund
;; version: 1.1.0
;; summary: Community crowdfunding protocol with milestone-based fund release and project categories
;; description: Smart contract for collecting funds for community projects with category-based organization and milestone releases

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-PROJECT-ENDED (err u104))
(define-constant ERR-PROJECT-NOT-FUNDED (err u105))
(define-constant ERR-MILESTONE-NOT-READY (err u106))
(define-constant ERR-ALREADY-CONTRIBUTED (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-DEADLINE-PASSED (err u109))
(define-constant ERR-MILESTONE-COMPLETED (err u110))
(define-constant ERR-REWARD-CLAIMED (err u111))
(define-constant ERR-REWARD-NOT-ELIGIBLE (err u112))
(define-constant ERR-INVALID-TIER (err u113))
(define-constant ERR-INVALID-CATEGORY (err u114))

(define-data-var next-project-id uint u1)
(define-data-var contract-owner principal tx-sender)
(define-data-var next-category-id uint u5)

(define-map projects uint {
  owner: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  funding-goal: uint,
  deadline: uint,
  total-raised: uint,
  milestone-count: uint,
  current-milestone: uint,
  is-funded: bool,
  is-completed: bool,
  created-at: uint,
  category-id: uint
})

(define-map categories uint {
  name: (string-ascii 50),
  active: bool
})

(define-map milestones {project-id: uint, milestone-id: uint} {
  title: (string-ascii 100),
  description: (string-ascii 300),
  funding-amount: uint,
  deadline: uint,
  is-completed: bool,
  votes-required: uint,
  approval-votes: uint
})

(define-map contributions {project-id: uint, contributor: principal} {
  amount: uint,
  contributed-at: uint,
  refunded: bool
})

(define-map project-contributors uint (list 100 principal))
(define-map milestone-voters {project-id: uint, milestone-id: uint, voter: principal} bool)

(define-map reward-tiers {project-id: uint, tier-id: uint} {
  title: (string-ascii 100),
  description: (string-ascii 300),
  min-contribution: uint,
  max-backers: uint,
  current-backers: uint,
  digital-reward: bool,
  reward-data: (string-ascii 500)
})

(define-map reward-claims {project-id: uint, tier-id: uint, contributor: principal} {
  claimed-at: uint,
  fulfilled: bool
})

(define-data-var next-tier-id uint u1)

(define-public (create-project 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (funding-goal uint)
  (deadline uint)
  (category-id uint)
  (milestone-titles (list 10 (string-ascii 100)))
  (milestone-descriptions (list 10 (string-ascii 300)))
  (milestone-amounts (list 10 uint))
  (milestone-deadlines (list 10 uint)))
  (let ((project-id (var-get next-project-id))
        (current-height stacks-block-height))
    (asserts! (> deadline current-height) ERR-DEADLINE-PASSED)
    (asserts! (> funding-goal u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (len milestone-titles) (len milestone-amounts)) ERR-INVALID-AMOUNT)
    (asserts! (is-some (map-get? categories category-id)) ERR-INVALID-CATEGORY)
    
    (map-set projects project-id {
      owner: tx-sender,
      title: title,
      description: description,
      funding-goal: funding-goal,
      deadline: deadline,
      total-raised: u0,
      milestone-count: (len milestone-titles),
      current-milestone: u0,
      is-funded: false,
      is-completed: false,
      created-at: current-height,
      category-id: category-id
    })
    
    (fold create-milestone-helper 
      (zip milestone-titles milestone-descriptions milestone-amounts milestone-deadlines)
      {project-id: project-id, milestone-id: u0})
    
    (var-set next-project-id (+ project-id u1))
    (ok project-id)))

(define-private (create-milestone-helper 
  (milestone-data {title: (string-ascii 100), description: (string-ascii 300), amount: uint, deadline: uint})
  (acc {project-id: uint, milestone-id: uint}))
  (let ((milestone-id (+ (get milestone-id acc) u1)))
    (map-set milestones 
      {project-id: (get project-id acc), milestone-id: milestone-id}
      {
        title: (get title milestone-data),
        description: (get description milestone-data),
        funding-amount: (get amount milestone-data),
        deadline: (get deadline milestone-data),
        is-completed: false,
        votes-required: u3,
        approval-votes: u0
      })
    {project-id: (get project-id acc), milestone-id: milestone-id}))

(define-private (zip (list-a (list 10 (string-ascii 100))) 
                    (list-b (list 10 (string-ascii 300))) 
                    (list-c (list 10 uint)) 
                    (list-d (list 10 uint)))
  (map zip-helper list-a list-b list-c list-d))

(define-private (zip-helper (a (string-ascii 100)) (b (string-ascii 300)) (c uint) (d uint))
  {title: a, description: b, amount: c, deadline: d})

(define-public (contribute (project-id uint) (amount uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (existing-contribution (map-get? contributions {project-id: project-id, contributor: tx-sender}))
        (current-height stacks-block-height))
    
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (< current-height (get deadline project)) ERR-DEADLINE-PASSED)
    (asserts! (not (get is-funded project)) ERR-PROJECT-ENDED)
    (asserts! (is-none existing-contribution) ERR-ALREADY-CONTRIBUTED)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set contributions {project-id: project-id, contributor: tx-sender} {
      amount: amount,
      contributed-at: current-height,
      refunded: false
    })
    
    (let ((new-total (+ (get total-raised project) amount))
          (contributors (default-to (list) (map-get? project-contributors project-id))))
      
      (map-set projects project-id (merge project {total-raised: new-total}))
      (map-set project-contributors project-id (unwrap! (as-max-len? (append contributors tx-sender) u100) ERR-UNAUTHORIZED))
      
      (if (>= new-total (get funding-goal project))
        (map-set projects project-id (merge project {total-raised: new-total, is-funded: true}))
        true)
      
      (ok new-total))))

(define-public (vote-milestone (project-id uint) (milestone-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (milestone (unwrap! (map-get? milestones {project-id: project-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
        (existing-vote (map-get? milestone-voters {project-id: project-id, milestone-id: milestone-id, voter: tx-sender}))
        (contribution (map-get? contributions {project-id: project-id, contributor: tx-sender})))
    
    (asserts! (get is-funded project) ERR-PROJECT-NOT-FUNDED)
    (asserts! (is-some contribution) ERR-UNAUTHORIZED)
    (asserts! (not (get is-completed milestone)) ERR-MILESTONE-COMPLETED)
    (asserts! (is-eq milestone-id (+ (get current-milestone project) u1)) ERR-MILESTONE-NOT-READY)
    (asserts! (is-none existing-vote) ERR-ALREADY-CONTRIBUTED)
    
    (map-set milestone-voters {project-id: project-id, milestone-id: milestone-id, voter: tx-sender} true)
    (let ((new-votes (+ (get approval-votes milestone) u1)))
      (map-set milestones {project-id: project-id, milestone-id: milestone-id}
        (merge milestone {approval-votes: new-votes}))
      (ok new-votes))))

(define-public (release-milestone-funds (project-id uint) (milestone-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (milestone (unwrap! (map-get? milestones {project-id: project-id, milestone-id: milestone-id}) ERR-NOT-FOUND)))
    
    (asserts! (is-eq tx-sender (get owner project)) ERR-UNAUTHORIZED)
    (asserts! (get is-funded project) ERR-PROJECT-NOT-FUNDED)
    (asserts! (not (get is-completed milestone)) ERR-MILESTONE-COMPLETED)
    (asserts! (>= (get approval-votes milestone) (get votes-required milestone)) ERR-MILESTONE-NOT-READY)
    (asserts! (is-eq milestone-id (+ (get current-milestone project) u1)) ERR-MILESTONE-NOT-READY)
    
    (try! (as-contract (stx-transfer? (get funding-amount milestone) tx-sender (get owner project))))
    
    (map-set milestones {project-id: project-id, milestone-id: milestone-id}
      (merge milestone {is-completed: true}))
    
    (map-set projects project-id 
      (merge project {current-milestone: milestone-id}))
    
    (if (is-eq milestone-id (get milestone-count project))
      (map-set projects project-id (merge project {current-milestone: milestone-id, is-completed: true}))
      true)
    
    (ok (get funding-amount milestone))))

(define-public (request-refund (project-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (contribution (unwrap! (map-get? contributions {project-id: project-id, contributor: tx-sender}) ERR-NOT-FOUND))
        (current-height stacks-block-height))
    
    (asserts! (not (get refunded contribution)) ERR-ALREADY-CONTRIBUTED)
    (asserts! (or 
      (and (not (get is-funded project)) (> current-height (get deadline project)))
      (and (get is-funded project) (> current-height (+ (get deadline project) u1440)))) ERR-UNAUTHORIZED)
    
    (try! (as-contract (stx-transfer? (get amount contribution) tx-sender tx-sender)))
    
    (map-set contributions {project-id: project-id, contributor: tx-sender}
      (merge contribution {refunded: true}))
    
    (ok (get amount contribution))))

(define-public (update-project (project-id uint) (new-description (string-ascii 500)))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner project)) ERR-UNAUTHORIZED)
    (map-set projects project-id (merge project {description: new-description}))
    (ok true)))

(define-public (create-reward-tier 
  (project-id uint)
  (title (string-ascii 100))
  (description (string-ascii 300))
  (min-contribution uint)
  (max-backers uint)
  (digital-reward bool)
  (reward-data (string-ascii 500)))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (tier-id (var-get next-tier-id)))
    
    (asserts! (is-eq tx-sender (get owner project)) ERR-UNAUTHORIZED)
    (asserts! (> min-contribution u0) ERR-INVALID-AMOUNT)
    (asserts! (> max-backers u0) ERR-INVALID-AMOUNT)
    (asserts! (not (get is-completed project)) ERR-PROJECT-ENDED)
    
    (map-set reward-tiers {project-id: project-id, tier-id: tier-id} {
      title: title,
      description: description,
      min-contribution: min-contribution,
      max-backers: max-backers,
      current-backers: u0,
      digital-reward: digital-reward,
      reward-data: reward-data
    })
    
    (var-set next-tier-id (+ tier-id u1))
    (ok tier-id)))

(define-public (claim-reward (project-id uint) (tier-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (tier (unwrap! (map-get? reward-tiers {project-id: project-id, tier-id: tier-id}) ERR-NOT-FOUND))
        (contribution (unwrap! (map-get? contributions {project-id: project-id, contributor: tx-sender}) ERR-NOT-FOUND))
        (existing-claim (map-get? reward-claims {project-id: project-id, tier-id: tier-id, contributor: tx-sender}))
        (current-height stacks-block-height))
    
    (asserts! (get is-completed project) ERR-PROJECT-NOT-FUNDED)
    (asserts! (is-none existing-claim) ERR-REWARD-CLAIMED)
    (asserts! (>= (get amount contribution) (get min-contribution tier)) ERR-REWARD-NOT-ELIGIBLE)
    (asserts! (< (get current-backers tier) (get max-backers tier)) ERR-INVALID-TIER)
    
    (map-set reward-claims {project-id: project-id, tier-id: tier-id, contributor: tx-sender} {
      claimed-at: current-height,
      fulfilled: false
    })
    
    (map-set reward-tiers {project-id: project-id, tier-id: tier-id}
      (merge tier {current-backers: (+ (get current-backers tier) u1)}))
    
    (ok true)))

(define-public (fulfill-reward (project-id uint) (tier-id uint) (contributor principal))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (claim (unwrap! (map-get? reward-claims {project-id: project-id, tier-id: tier-id, contributor: contributor}) ERR-NOT-FOUND)))
    
    (asserts! (is-eq tx-sender (get owner project)) ERR-UNAUTHORIZED)
    (asserts! (not (get fulfilled claim)) ERR-REWARD-CLAIMED)
    
    (map-set reward-claims {project-id: project-id, tier-id: tier-id, contributor: contributor}
      (merge claim {fulfilled: true}))
    
    (ok true)))

(define-public (emergency-pause (project-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (map-set projects project-id (merge project {is-completed: true}))
    (ok true)))

(define-public (add-category (name (string-ascii 50)))
  (let ((category-id (var-get next-category-id)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (map-set categories category-id {name: name, active: true})
    (var-set next-category-id (+ category-id u1))
    (ok category-id)))

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id))

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? milestones {project-id: project-id, milestone-id: milestone-id}))

(define-read-only (get-contribution (project-id uint) (contributor principal))
  (map-get? contributions {project-id: project-id, contributor: contributor}))

(define-read-only (get-project-contributors (project-id uint))
  (map-get? project-contributors project-id))

(define-read-only (has-voted-milestone (project-id uint) (milestone-id uint) (voter principal))
  (is-some (map-get? milestone-voters {project-id: project-id, milestone-id: milestone-id, voter: voter})))

(define-read-only (get-next-project-id)
  (var-get next-project-id))

(define-read-only (get-contract-owner)
  (var-get contract-owner))

(define-read-only (calculate-funding-progress (project-id uint))
  (match (map-get? projects project-id)
    project (ok {
      raised: (get total-raised project),
      goal: (get funding-goal project),
      percentage: (/ (* (get total-raised project) u100) (get funding-goal project))
    })
    ERR-NOT-FOUND))

(define-read-only (is-project-active (project-id uint))
  (match (map-get? projects project-id)
    project (and 
      (not (get is-completed project))
      (< stacks-block-height (get deadline project)))
    false))

(define-read-only (get-milestone-progress (project-id uint) (milestone-id uint))
  (match (map-get? milestones {project-id: project-id, milestone-id: milestone-id})
    milestone (ok {
      votes: (get approval-votes milestone),
      required: (get votes-required milestone),
      completed: (get is-completed milestone)
    })
    ERR-NOT-FOUND))

(define-read-only (can-release-milestone (project-id uint) (milestone-id uint))
  (match (get-project project-id)
    project (match (get-milestone project-id milestone-id)
      milestone (ok (and
        (get is-funded project)
        (not (get is-completed milestone))
        (>= (get approval-votes milestone) (get votes-required milestone))
        (is-eq milestone-id (+ (get current-milestone project) u1))))
      ERR-NOT-FOUND)
    ERR-NOT-FOUND))

(define-read-only (get-total-contract-balance)
  (stx-get-balance (as-contract tx-sender)))

(define-read-only (get-refundable-amount (project-id uint) (contributor principal))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (contribution (map-get? contributions {project-id: project-id, contributor: contributor}))
        (current-height stacks-block-height))
    (match contribution
      contrib (if (and 
        (not (get refunded contrib))
        (or 
          (and (not (get is-funded project)) (> current-height (get deadline project)))
          (and (get is-funded project) (> current-height (+ (get deadline project) u1440)))))
        (ok (get amount contrib))
        (ok u0))
      (ok u0))))

(define-public (bulk-refund (project-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
        (contributors (default-to (list) (map-get? project-contributors project-id)))
        (current-height stacks-block-height))
    
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (or 
      (and (not (get is-funded project)) (> current-height (get deadline project)))
      (and (get is-funded project) (> current-height (+ (get deadline project) u2880)))) ERR-UNAUTHORIZED)
    
    (fold process-refund contributors {project-id: project-id, success: true})
    (ok true)))

(define-private (process-refund (contributor principal) (acc {project-id: uint, success: bool}))
  (let ((project-id (get project-id acc)))
    (match (map-get? contributions {project-id: project-id, contributor: contributor})
      contribution (if (not (get refunded contribution))
        (begin
          (unwrap-panic (as-contract (stx-transfer? (get amount contribution) tx-sender contributor)))
          (map-set contributions {project-id: project-id, contributor: contributor}
            (merge contribution {refunded: true}))
          acc)
        acc)
      acc)))

(define-read-only (get-project-stats (project-id uint))
  (match (map-get? projects project-id)
    project (let ((contributors (default-to (list) (map-get? project-contributors project-id))))
      (ok {
        funding-progress: (/ (* (get total-raised project) u100) (get funding-goal project)),
        contributor-count: (len contributors),
        days-remaining: (if (> (get deadline project) stacks-block-height)
          (- (get deadline project) stacks-block-height)
          u0),
        milestone-progress: (/ (* (get current-milestone project) u100) (get milestone-count project))
      }))
    ERR-NOT-FOUND))

(define-read-only (get-reward-tier (project-id uint) (tier-id uint))
  (map-get? reward-tiers {project-id: project-id, tier-id: tier-id}))

(define-read-only (get-reward-claim (project-id uint) (tier-id uint) (contributor principal))
  (map-get? reward-claims {project-id: project-id, tier-id: tier-id, contributor: contributor}))

(define-read-only (is-eligible-for-tier (project-id uint) (tier-id uint) (contributor principal))
  (match (get-reward-tier project-id tier-id)
    tier (match (get-contribution project-id contributor)
      contribution (ok {
        eligible: (>= (get amount contribution) (get min-contribution tier)),
        contribution-amount: (get amount contribution),
        min-required: (get min-contribution tier),
        tier-available: (< (get current-backers tier) (get max-backers tier))
      })
      ERR-NOT-FOUND)
    ERR-NOT-FOUND))

(define-read-only (get-contributor-rewards (project-id uint) (contributor principal))
  (let ((contribution (map-get? contributions {project-id: project-id, contributor: contributor})))
    (match contribution
      contrib (ok {
        contribution-amount: (get amount contrib),
        can-claim-rewards: true
      })
      ERR-NOT-FOUND)))

(define-read-only (get-tier-availability (project-id uint) (tier-id uint))
  (match (get-reward-tier project-id tier-id)
    tier (ok {
      available-spots: (- (get max-backers tier) (get current-backers tier)),
      is-full: (>= (get current-backers tier) (get max-backers tier)),
      current-backers: (get current-backers tier),
      max-backers: (get max-backers tier)
    })
    ERR-NOT-FOUND))

(define-read-only (get-next-tier-id)
  (var-get next-tier-id))

(define-read-only (get-category (category-id uint))
  (map-get? categories category-id))

(define-read-only (get-total-categories)
  (var-get next-category-id))

(define-read-only (get-project-category (project-id uint))
  (match (map-get? projects project-id)
    project (ok (get category-id project))
    ERR-NOT-FOUND))

(map-set categories u1 {name: "Technology", active: true})
(map-set categories u2 {name: "Health", active: true})
(map-set categories u3 {name: "Environment", active: true})
(map-set categories u4 {name: "Education", active: true})
